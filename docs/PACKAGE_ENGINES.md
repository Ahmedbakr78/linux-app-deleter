# Package Engines & Home Data Matching Reference

This reference documents how each of the five engines in [`delete-app.sh`](../delete-app.sh) discovers applications, estimates sizes, maps user data folders, and performs uninstallation.

---

## Engine Comparison Overview

```mermaid
flowchart TB
    subgraph Engines ["Discovery & Removal Engines"]
        E1["Flatpak Engine\n(flatpak list / flatpak uninstall)"]
        E2["Snap Engine\n(snap list / snap remove)"]
        E3["APT Engine\n(dpkg -S + dpkg-query / apt-get purge)"]
        E4["AppImage & Local Engine\n(~/.local/share/applications + ~/AppImages)"]
        E5["Leftover Data Engine\n(Orphan ~/.var/app, ~/snap, broken .desktop)"]
    end

    E1 & E2 & E3 & E4 --> Correlator["attach_user_data_paths()"]
    E5 --> UI["AppDeleterWindow"]
    Correlator --> UI
```

---

## 1. Flatpak Engine

### Discovery
- Runs `flatpak list --app --columns=name,application,origin,installation,size`.
- Tracks both `system` (`/var/lib/flatpak`) and `user` (`~/.local/share/flatpak`) installations via composite key `flatpak:<installation>:<app_id>`.
- Enriches summary & icon from `Gio.DesktopAppInfo` (`<app_id>.desktop`).

### User Data Mapping
- **Primary (pre-checked)**: `~/.var/app/<app_id>` (`Sandbox Data`).
- **Secondary (unchecked by default)**: Any match in `~/.config`, `~/.local/share`, `~/.cache`, `~/.local/state`, `KNOWN_DATA_HINTS`, or `~/.<token>`. Because Flatpak isolates sandbox data inside `~/.var/app/<app_id>`, host folders outside the sandbox are left unchecked with a clarifying note (especially if a native/Snap variant with the same token is also installed).

### Removal Semantics
- If `~/.var/app/<app_id>` is checked and **Move to Trash** is **off**: runs `flatpak uninstall -y --noninteractive --<installation> --delete-data <app_id>`.
- If **Move to Trash** is **on** (or `~/.var/app/<app_id>` is unchecked): omits `--delete-data` so Flatpak does not permanently erase `~/.var/app/<app_id>`; checked folders are then sent to Trash via `gio trash` by the user-space cleanup step.

---

## 2. Snap Engine

### Discovery
- Runs `snap list --color=never`.
- Classifies infrastructure/base snaps (`bare`, `snapd`, `core*`, `gnome-*`, `gtk-common-themes`, `mesa-*`, `kf5-*`, `kde-frameworks-*`, `wine-platform*`) as `is_system=True` (`is_desktop_app=False`) so they stay out of the default **Apps** view.
- Computes package disk usage by summing `/var/lib/snapd/snaps/<name>_*.snap` and reads friendly name/icon from `/var/lib/snapd/desktop/applications/<name>_*.desktop`.

### User Data Mapping
- **Primary (pre-checked)**: `~/snap/<name>` (`Snap Data`).
- **Shared Hints**: E.g. `firefox` checks `~/.mozilla` and `~/.cache/mozilla` (automatically left unchecked if an APT or Flatpak Firefox install also exists).

### Removal Semantics
- Runs `snap remove [--purge] --terminate <name>` inside the batched `pkexec` script.
- Passing `--purge` removes the snap and skips saving a compressed snapshot of `~/snap/<name>`.
- If the user unchecks `~/snap/<name>`, `--purge` is omitted so Snap preserves a restorable snapshot.
- If **Move to Trash** is checked, `~/snap/<name>` is trashed via `gio trash` **before** `snap remove --purge` executes.

---

## 3. APT / `.deb` Engine

### Discovery
- Calls `apt-mark showmanual` to identify user-requested packages.
- Batches `dpkg -S` over `/usr/share/applications/*.desktop` and `/usr/local/share/applications/*.desktop` (300 files per call) to map desktop launchers to owning `.deb` packages.
- Executes a single `dpkg-query -W -f=...` call across all installed packages for `Installed-Size` (KiB -> bytes), `Essential`, `Priority`, `Status`, and `binary:Summary`.
- Visible desktop apps (`NoDisplay != true` and `Hidden != true`) appear in **Apps** mode; manual CLI/system packages appear in **All APT** mode.

### User Data Mapping
- Builds candidate tokens from: package name, `.desktop` `Name`, `.desktop` basename, executable basename, and non-generic `StartupWMClass`.
- Checks exact matches in `~/.config`, `~/.local/share`, `~/.cache`, `~/.local/state`, KDE `*rc` files in `~/.config`, `KNOWN_DATA_HINTS`, and `~/.<token>` (`len >= 4`).

### Removal Semantics
- Batches `DEBIAN_FRONTEND=noninteractive apt-get purge -y <pkg1> <pkg2> ...` into the single `pkexec` script.
- Optionally appends `DEBIAN_FRONTEND=noninteractive apt-get autoremove --purge -y` if the user checked the autoremove box.

---

## 4. AppImage & Local Portable App Engine

### Discovery
1. Scans `~/.local/share/applications/*.desktop` (skipping entries whose executable is `flatpak`, `snap`, `gapplication`, `xdg-open`, or outside safe user-app paths such as `~/Music` or `~/Documents`).
2. Walks `~/AppImages`, `~/Applications`, and `~/.local/bin` (up to depth 2, skipping `.icons` and `squashfs-root`) for `*.AppImage` / `*.appimage` binaries.
3. Deduplicates entries by resolved real path (`os.path.realpath`).

### App File vs. User Data Separation
- **`app_files`** (removed when the app checkbox is active):
  - If inside a dedicated folder `~/Applications/<AppName>/...`: marks `~/Applications/<AppName>` (`App Bundle`) and computes full folder size.
  - Otherwise: marks the single `.AppImage` / executable file.
  - Includes the linked `~/.local/share/applications/*.desktop` launcher and any Gear Lever / local sidecar icon under `~/AppImages/.icons/` or `~/.local/share/icons/`.
- **`data_paths`** (toggled independently by data checkboxes / **App Only**):
  - Strips Gear Lever hash suffixes like `stacer.appimage_e99485e` -> `stacer` so `~/.config/stacer` matches cleanly.
  - Supports reverse-DNS folders (e.g. `helium.AppImage` -> `~/.config/net.imput.helium`).

---

## 5. Leftover Data Engine

Surfaces orphaned artifacts even when the parent application was previously uninstalled via CLI or another store:
1. **`~/.var/app/<id>`** directories whose `<id>` is not present in `flatpak list --app`.
2. **`~/snap/<name>`** directories whose `<name>` is not present in `snap list`.
3. **Broken `.desktop` launchers** in `~/.local/share/applications/` whose `TryExec` or `$HOME`-scoped `Exec` target no longer exists.
