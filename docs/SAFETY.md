# Safety & Security Model

**Linux App & Data Deleter** performs permanent package removals and home-directory cleanups. Every stage of discovery, confirmation, privilege elevation, and path deletion is engineered around strict defensive invariants.

---

## 1. Mandatory Interactive Confirmation

No package removal or file deletion ever occurs without explicit modal confirmation:

- Both GTK 3 (`ConfirmDeleteDialog`) and Zenity (`zenity --question --default-cancel`) ask clearly:
  > **Do you want to delete "<AppName>" and its data?** *(or "Do you want to delete these N items and their data?")*
- **Cancel** (`Gtk.ResponseType.CANCEL`) is always the default response and receives initial keyboard focus (`cancel_btn.grab_focus()`), preventing accidental `Enter` confirmation.
- Every individual application and every discovered user data path is shown with its own checkbox and exact byte size before anything runs.

---

## 2. Privilege Separation & Strict Allowlist Validation

```mermaid
flowchart TD
    Inputs["User-Confirmed Plan"] --> CheckKind{"Operation Type?"}
    CheckKind -- "APT / Snap Removal" --> Regex{"Matches VALID_APT_NAME_RE / VALID_SNAP_NAME_RE?"}
    Regex -- "No" --> RejectPkg["Log error & skip invalid identifier"]
    Regex -- "Yes" --> Quote["shlex.quote(pkg) into temp bash script"]
    Quote --> Pkexec["Run via pkexec /bin/bash <script> (Root ONLY runs apt-get / snap)"]

    CheckKind -- "User Home Data / AppImage / Launcher" --> NeverRoot["Runs strictly as current UID (NEVER pkexec)"]
    NeverRoot --> PathGate{"is_safe_user_delete_path(path)?"}
    PathGate -- "No" --> RejectPath["Refuse unsafe path & log error"]
    PathGate -- "Yes" --> SymlinkGate{"os.path.islink(path)?"}
    SymlinkGate -- "Yes" --> UnlinkOnly["os.unlink(path) — never recurse into symlink target"]
    SymlinkGate -- "No" --> DeleteSafe["gio trash or shutil.rmtree / os.unlink"]
```

### Why Root Never Touches `$HOME`
Even if a bug or unexpected `.desktop` file existed, `pkexec` **only** receives validated `snap remove` and `apt-get purge` package names. Every file/folder inside `/home/<user>` is evaluated and deleted strictly as the unprivileged user.

### Identifier Validation Regexes
- **APT packages**: `^[a-z0-9][a-z0-9+._-]+$`
- **Flatpak IDs**: `^[A-Za-z0-9_.-]+$`
- **Snap names**: `^[a-z0-9][a-z0-9-]+$`

---

## 3. Home Path Protection (`is_safe_user_delete_path`)

Before any home path is attached to an `AppEntry` **and** again immediately before `_delete_user_path()` touches disk, `is_safe_user_delete_path()` enforces:

1. `os.path.abspath(path)` must reside strictly inside `os.path.realpath(os.path.expanduser("~")) + os.sep`.
2. The relative path must **not** appear in `PROTECTED_REL_PATHS`:
   - Root & personal folders: `.`, `Desktop`, `Documents`, `Downloads`, `Music`, `Pictures`, `Videos`, `Public`, `Templates`
   - XDG & ecosystem containers: `.config`, `.local`, `.local/share`, `.local/state`, `.local/bin`, `.cache`, `.var`, `.var/app`, `snap`, `AppImages`, `Applications`
   - Security & desktop plumbing: `.ssh`, `.gnupg`, `.pki`, `.bash_history`, `.bashrc`, `.profile`, `.zshrc`, `.themes`, `.icons`, `.fonts`, `.local/share/applications`, `.local/share/icons`, `.local/share/themes`, `.local/share/fonts`, `.local/share/keyrings`, `.local/share/Trash`, `.local/share/flatpak`, `.local/share/gvfs-metadata`, `.config/autostart`, `.config/dconf`, `.config/gtk-3.0`, `.config/gtk-4.0`, `.config/pulse`, `.config/systemd`, `.config/environment.d`, `.config/mimeapps.list`
3. Top-level user directories (`Desktop`, `Documents`, `Downloads`, `Music`, `Pictures`, `Videos`, `Public`, `Templates`, `.ssh`, `.gnupg`) also block any nested children from being added as app executables or data.

---

## 4. Collision Avoidance in Data Matching

### Generic Token & WMClass Filtering
- `GENERIC_TOKENS` (`app`, `bin`, `python3`, `browser`, `editor`, `launcher`, `chromium`, etc.) are never indexed as standalone directory names.
- `GENERIC_WM_CLASSES` (`chromium`, `chromium-browser`, `google-chrome`, `brave-browser`, `microsoft-edge`, `electron`, `firefox`, `mozilla`) are excluded from `StartupWMClass` matching so web-app or PWA launchers (e.g. a Chromium `--app=` launcher) never claim `~/.config/chromium`.

### Native-vs-Flatpak Isolation
Flatpaks isolate their runtime data inside `~/.var/app/<app-id>`. If a user has both a native/Snap install and a Flatpak install (or previously migrated), host paths like `~/.config/Code` or `~/.config/vivaldi` matched to a Flatpak are shown **unchecked by default** (`is_primary=False`) with an explicit warning note.

---

## 5. System & Runtime Package Protection

- **APT Critical Packages (`CRITICAL_APT_EXACT` & `CRITICAL_APT_PREFIXES`)**:
  - Packages marked `Essential: yes`, `Priority: required` or `important`, or matching core OS/desktop packages (`apt`, `dpkg`, `systemd`, `bash`, `sudo`, `libc6`, `gnome-shell`, `gdm3`, `xorg`, `xwayland`, `network-manager`, `polkitd`, `python3-gi`, `zorin-os-*`, `ubuntu-*`, `linux-image-*`, etc.) carry an amber `[system]` badge.
  - **Select All (`Ctrl+A`)** automatically skips `[system]` entries.
  - Selecting any `[system]` package manually displays a prominent red `WARNING` banner inside `ConfirmDeleteDialog`.
- **Snap Runtime Filtering (`SNAP_INFRA_EXACT` & `SNAP_INFRA_RE`)**:
  - Base and platform snaps (`bare`, `snapd`, `core*`, `gnome-*`, `gtk-common-themes`, `mesa-*`, `kf5-*`, `kde-frameworks-*`, `wine-platform*`) are tagged `[system]` and excluded from the default **Apps** view.

---

## 6. UI Escaping & Simulation Mode

- All dynamic labels, package summaries, and home paths rendered via GTK Pango markup pass through `GLib.markup_escape_text()`.
- Zenity confirmation and summary prompts always pass `--no-markup`.
- Passing `--dry-run` forces non-destructive simulation across both GTK 3 and Zenity, logging every command (`[DRY RUN] $ ...`) and file path (`[DRY RUN] Delete / Move to Trash: ...`) without altering the system.
