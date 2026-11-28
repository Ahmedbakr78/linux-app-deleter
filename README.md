<p align="center">
  <img src="docs/assets/banner.svg" alt="Linux App &amp; Data Deleter Banner" width="100%">
</p>

<h1 align="center">Linux App &amp; Data Deleter</h1>

<p align="center">
  <strong>A comprehensive, zero-dependency single-file <code>.sh</code> GUI uninstaller for Linux desktops — removing Flatpak, Snap, APT, and AppImage applications together with their user data, config, cache, launchers, and orphaned leftovers after explicit per-item confirmation.</strong>
</p>

<p align="center">
  <a href="https://ahmedbakr78.github.io/linux-app-deleter/"><img src="https://img.shields.io/badge/Website-GitHub%20Pages-2563eb?style=for-the-badge&logo=githubpages&logoColor=white" alt="Website"></a>
  <a href="https://github.com/Ahmedbakr78/linux-app-deleter/releases"><img src="https://img.shields.io/github/v/release/Ahmedbakr78/linux-app-deleter?style=for-the-badge&color=16a34a" alt="Latest Release"></a>
  <a href="https://github.com/Ahmedbakr78/linux-app-deleter/actions/workflows/ci.yml"><img src="https://img.shields.io/github/actions/workflow/status/Ahmedbakr78/linux-app-deleter/ci.yml?branch=main&style=for-the-badge&label=CI" alt="CI Status"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-f59e0b?style=for-the-badge" alt="MIT License"></a>
  <img src="https://img.shields.io/badge/Platform-Linux%20(Wayland%20%26%20X11)-6366f1?style=for-the-badge&logo=linux&logoColor=white" alt="Platform">
  <img src="https://img.shields.io/badge/UI-GTK%203%20%2B%20Zenity%204%20Checklist-0ea5e9?style=for-the-badge" alt="GTK3 and Zenity">
  <img src="https://img.shields.io/badge/Engines-Flatpak%20%7C%20Snap%20%7C%20APT%20%7C%20AppImage-ec4899?style=for-the-badge" alt="Supported Engines">
</p>

---

## Table of Contents

- [Overview](#overview)
- [Why Linux App & Data Deleter?](#why-linux-app--data-deleter)
- [Complete Feature Matrix](#complete-feature-matrix)
- [System Architecture](#system-architecture)
- [Multi-Source Discovery Pipeline](#multi-source-discovery-pipeline)
- [Home Data Correlation & Collision-Avoidance Engine](#home-data-correlation--collision-avoidance-engine)
- [Multi-Selector State Machine](#multi-selector-state-machine)
- [Interactive Confirmation & Safe Execution Sequence](#interactive-confirmation--safe-execution-sequence)
- [Privilege Boundary & Path Security Architecture](#privilege-boundary--path-security-architecture)
- [Asynchronous Disk-Size Scanner & GTK 3 Model Chain](#asynchronous-disk-size-scanner--gtk-3-model-chain)
- [Data Deletion Decision Matrix (Trash vs. Permanent)](#data-deletion-decision-matrix-trash-vs-permanent)
- [Quick Start & Installation](#quick-start--installation)
- [CLI Options](#cli-options)
- [View Modes, Multi-Selector & Keyboard Shortcuts](#view-modes-multi-selector--keyboard-shortcuts)
- [Per-Engine Uninstall & Cleanup Behavior](#per-engine-uninstall--cleanup-behavior)
- [Safety Guarantees & Protected Paths](#safety-guarantees--protected-paths)
- [Comparison with Other Linux Cleanup Tools](#comparison-with-other-linux-cleanup-tools)
- [Documentation Index](#documentation-index)
- [Troubleshooting & FAQ](#troubleshooting--faq)
- [Contributing & License](#contributing--license)

---

## Overview

**Linux App & Data Deleter** (`delete-app.sh`) is a self-contained executable Bash script that launches a native desktop GUI to inspect, select, and completely remove applications **together with their associated user data, configs, caches, desktop launchers, and leftover folders** on Ubuntu, Debian, and Zorin OS desktops (tested on **Zorin OS 18.1 / Ubuntu 24.04 Noble GNOME Wayland**).

Traditional package commands (`apt remove`, `flatpak uninstall`, `snap remove`, or manually deleting an `.AppImage`) routinely leave behind gigabytes of sandbox folders (`~/.var/app/<id>`), configuration trees (`~/.config/*`), caches (`~/.cache/*`), `.local/share` state, KDE `*rc` files, reverse-DNS folders (`~/.config/net.imput.*`), Snap snapshots, or broken `.desktop` shortcuts.

**Linux App & Data Deleter** solves this cleanly inside one portable `.sh` script with **zero `pip` dependencies**:

1. **Unifies 5 discovery & cleanup engines**: **Flatpak**, **Snap**, **APT (`.deb`)**, **AppImage / Local Portable Apps**, and **Leftover / Orphan Data**.
2. **Discovers user data automatically and calculates disk sizes asynchronously** without blocking the UI.
3. **Provides a first-class checkbox multi-selector** in both the primary **GTK 3** interface and the **Zenity 4 `--checklist`** fallback.
4. **Always asks before deleting anything** (`ConfirmDeleteDialog` asking *"Do you want to delete ... and its data?"*), showing per-app and per-folder checkboxes, live space-to-free totals, optional **Move to Trash** (`gio trash`), optional **APT `autoremove --purge`**, and a full **`--dry-run` simulation mode**.

> Live project website & interactive simulator: **[https://ahmedbakr78.github.io/linux-app-deleter/](https://ahmedbakr78.github.io/linux-app-deleter/)**

---

## Why Linux App & Data Deleter?

On a modern Linux workstation, software arrives from four completely separate ecosystems—and every ecosystem scatters files differently:

| Ecosystem | Where the App Lives | What Standard Uninstall Leaves Behind | How `delete-app.sh` Cleans It |
| :--- | :--- | :--- | :--- |
| **Flatpak** | `/var/lib/flatpak` or `~/.local/share/flatpak` | `~/.var/app/<app-id>` (often **hundreds of MB to 10+ GB**) + external `~/.config` host folders when filesystem permissions were granted | Runs `flatpak uninstall --delete-data` (or preserves/trashes `~/.var/app/<id>` via `gio trash` per your checkbox) and flags optional host folders |
| **Snap** | `/var/lib/snapd/snaps/*.snap` | Automatic compressed data **snapshots** unless `--purge` is passed, plus potential shared configs like `~/.mozilla` | Runs `snap remove --purge --terminate` (or saves a snapshot if you uncheck `~/snap/<name>`, or trashes `~/snap/<name>` first if Trash is checked) |
| **APT (`.deb`)** | `/usr/bin`, `/usr/share`, `/etc` | System `/etc` configs on plain `apt remove`, unused dependencies, and **all** user files in `~/.config`, `~/.local/share`, `~/.cache`, `~/.config/*rc` | Batches `apt-get purge -y` (+ optional `apt-get autoremove --purge -y`) in one `pkexec` prompt and cleans matched user home data |
| **AppImage / Local** | `~/AppImages`, `~/Applications`, `~/.local/bin` | Orphan `.desktop` launchers in `~/.local/share/applications`, sidecar icons in `.icons/`, and `~/.config`/`~/.cache` directories | Removes the AppImage or dedicated `~/Applications/<App>` bundle, its `.desktop` file, sidecar icon, and matched user data |
| **Already Uninstalled** | *(App removed earlier)* | Orphaned `~/.var/app/<id>`, leftover `~/snap/<name>`, and broken `.desktop` entries pointing to deleted files | Dedicated **Leftover Data** view surfaces and cleans orphaned folders and broken launchers directly |

---

## Complete Feature Matrix

| Category | Capability | Details |
| :--- | :--- | :--- |
| **5 Unified Engines** | Flatpak, Snap, APT, AppImage/Local, Leftover | Scans all package ecosystems and local portable binaries in under ~1 second (`~0.7s` on typical desktop setups). |
| **3 View Modes** | **Apps**, **All APT**, **Leftover Data** | **Apps** shows desktop applications cleanly; **All APT** exposes manually installed CLI/system packages (`--all`); **Leftover Data** catches orphaned `~/.var/app`, `~/snap`, and broken `.desktop` entries. |
| **Multi-Selector** | Checkboxes, Bulk Controls, Shortcuts | Clickable `✓` column (`Gtk.CellRendererToggle`), **Select All** (`Ctrl+A`, automatically skips `[system]` packages), **Clear**, `Space` toggle, persistent checked set across searches/sorts, and Zenity `--checklist`. |
| **Smart Data Scanner** | Deep Home Correlation + Async Sizing | Matches sandbox dirs, curated `KNOWN_DATA_HINTS`, exact tokens, reverse-DNS directories (`net.imput.helium`), KDE `*rc` files (`akregatorrc`), and dot-dirs, while a background worker thread calculates sizes via `os.scandir`. |
| **Mandatory Confirmation** | Per-Item Checkboxes + Space Totals | Every delete opens `ConfirmDeleteDialog` with **Cancel** focused by default, individual checkboxes for each app and data folder, **Select All Data** / **App Only (No Data)** presets, and live byte totals. |
| **Recovery & Dry Run** | Move to Trash & `--dry-run` | Optional `gio trash` mode recovers user folders from Trash; `--dry-run` simulates every command and file deletion with zero system modifications. |
| **Running App Guard** | Live Process Detection | Inspects `/proc/<pid>/cgroup` and `cmdline` for running processes of any selected app and offers clean `SIGTERM` shutdown before removal. |
| **Privilege Isolation** | Single `pkexec` Batch + Non-Root `$HOME` | Privileged `apt-get`/`snap` calls are regex-validated and combined into one `pkexec` prompt; user home deletions **never** run as root and are protected by `PROTECTED_REL_PATHS`. |
| **UI & Convenience** | Source Filter, Open Folder, Tooltips | Filter dropdown (`All Sources`, `Flatpak`, `Snap`, `APT`, `AppImage`), **Open Data Folder** (`xdg-open`), hover tooltips showing full data breakdown, and live streaming `ProgressDialog`. |

---

## System Architecture

```mermaid
flowchart TB
    Start["User launches delete-app.sh"] --> Flags["Parse CLI flags (--all, --zenity, --dry-run, --help)"]
    Flags --> DisplayCheck{"DISPLAY or WAYLAND_DISPLAY set?"}
    DisplayCheck -- "No" --> ErrDisplay["Print display error to stderr and exit 1"]
    DisplayCheck -- "Yes" --> Backend{"--zenity == 0 and python3 + Gtk 3.0 available?"}

    Backend -- "Yes (Primary GUI)" --> PyGTK["Launch Embedded Python 3 GTK 3 App"]
    Backend -- "No (Fallback)" --> ZenityCheck{"zenity installed?"}
    ZenityCheck -- "No" --> ErrNoGUI["Print missing GUI toolkit error and exit 1"]
    ZenityCheck -- "Yes" --> ZenityUI["Run run_zenity_fallback checklist loop"]

    subgraph GTK3 ["AppDeleterWindow (GTK 3)"]
        Discover["discover_apps() — 5 Engines"]
        Correlate["attach_user_data_paths()"]
        ModelChain["ListStore -> TreeModelFilter -> TreeModelSort"]
        BgScanner["Background Thread (compute_path_size via os.scandir)"]
        TreeUI["Gtk.TreeView (✓ Checkboxes, Icons, Tooltips, Multi-Select)"]
        ProcCheck["find_running_pids_for_apps()"]
        Confirm["ConfirmDeleteDialog (Per-App & Per-Path Checkboxes)"]
        Executor["ProgressDialog + Worker Thread"]

        Discover --> Correlate --> ModelChain --> TreeUI
        Correlate --> BgScanner -->|"GLib.idle_add"| ModelChain
        TreeUI --> ProcCheck --> Confirm --> Executor
        Executor -->|"Refresh on finish"| Discover
    end

    PyGTK --> GTK3
```

---

## Multi-Source Discovery Pipeline

Every refresh invokes `discover_apps()` across five dedicated stages without spawning slow per-package subprocess loops:

```mermaid
flowchart LR
    subgraph S1 ["1. Flatpak Engine"]
        FP["flatpak list --app --columns=name,application,origin,installation,size"]
        FP --> FPParse["Parse name, app_id, origin, system/user, human size"]
    end

    subgraph S2 ["2. Snap Engine"]
        SN["snap list --color=never"]
        SN --> SNFilter["Classify base/runtime snaps via SNAP_INFRA_EXACT & SNAP_INFRA_RE"]
        SNFilter --> SNSize["Sum /var/lib/snapd/snaps/<name>_*.snap + read desktop metadata"]
    end

    subgraph S3 ["3. APT / DEB Engine"]
        AM["apt-mark showmanual"]
        DS["Batched dpkg -S on /usr/share/applications/*.desktop (chunks of 300)"]
        DQ["Single dpkg-query -W for Size, Essential, Priority, Status, Summary"]
        AM & DS & DQ --> APTBuild["Build desktop apps + manual CLI packages; tag CRITICAL_APT_* as system"]
    end

    subgraph S4 ["4. AppImage & Local Apps"]
        LD["Scan ~/.local/share/applications/*.desktop (skip flatpak/snap wrappers)"]
        Dirs["Walk ~/AppImages, ~/Applications, ~/.local/bin (depth <= 2)"]
        LD & Dirs --> LocalBuild["Group AppImage + .desktop + ~/AppImages/.icons or ~/Applications/<AppDir>"]
    end

    subgraph S5 ["5. Leftover Data Engine"]
        OV["~/.var/app/* not in Flatpak IDs"]
        OS["~/snap/* not in Snap names"]
        OB["Broken ~/.local/share/applications/*.desktop (missing target)"]
        OV & OS & OB --> LeftBuild["Emit Leftover Data entries"]
    end

    S1 & S2 & S3 & S4 --> HomeCorrelate["attach_user_data_paths()"]
    S5 --> FinalList["Unified List[AppEntry]"]
    HomeCorrelate --> FinalList
```

---

## Home Data Correlation & Collision-Avoidance Engine

Blind substring matching on app names (e.g. matching `code`, `app`, or `browser`) is dangerous. `linux-app-deleter` uses a multi-layered exact index and collision-avoidance pipeline:

```mermaid
flowchart TD
    HomeDirs["scan_home_data_dirs()"] --> IndexExact["Index exact lowercase names in ~/.config, ~/.local/share, ~/.cache, ~/.local/state"]
    HomeDirs --> IndexRDNS["Index reverse-DNS folder tails (len >= 5, e.g. net.imput.helium -> helium)"]
    HomeDirs --> IndexRC["Index KDE *rc config files in ~/.config (len >= 6, e.g. akregatorrc -> akregator)"]

    AppMeta["App Identifiers: pkg_id, name, exec_names, clean_stem"] --> WMCheck{"StartupWMClass in GENERIC_WM_CLASSES?"}
    WMCheck -- "Yes (e.g. chromium-browser, electron)" --> SkipWM["Ignore WMClass to prevent matching ~/.config/chromium"]
    WMCheck -- "No" --> Tokens["_normalized_tokens() (exclude GENERIC_TOKENS)"]

    Tokens --> Sources{"App Source?"}
    Sources -- "Flatpak" --> FPPrimary["Pre-check ~/.var/app/<id> (Sandbox Data)"]
    Sources -- "Flatpak" --> FPExt["Any host ~/.config or KNOWN_DATA_HINTS match -> UNCHECKED by default with note"]
    Sources -- "Snap" --> SNPrimary["Pre-check ~/snap/<name> (Snap Data)"]
    Sources -- "Snap" --> SNShared["Check KNOWN_DATA_HINTS (e.g. ~/.mozilla); uncheck if native Firefox also installed"]
    Sources -- "APT / AppImage" --> NativePrimary["Pre-check exact matches in index, KNOWN_DATA_HINTS, and ~/.<token> (len >= 4)"]

    FPPrimary & FPExt & SNPrimary & SNShared & NativePrimary --> SafeGate{"is_safe_user_delete_path(path)?"}
    SafeGate -- "In PROTECTED_REL_PATHS or outside HOME" --> Reject["Reject path"]
    SafeGate -- "Safe" --> Attach["Attach DataPathItem with category & pre-check state"]
```

---

## Multi-Selector State Machine

Both mouse checkbox workflows, keyboard selection, and single-click fallbacks coexist cleanly without interfering with each other:

```mermaid
stateDiagram-v2
    [*] --> Idle: "Window opens (checked_keys empty)"
    Idle --> Highlighted: "Click or Shift/Ctrl-click row(s)"
    Idle --> MultiChecked: "Click ✓ checkbox / Select All / Ctrl+A"
    Highlighted --> MultiChecked: "Press Space or click ✓ checkbox"
    MultiChecked --> MultiChecked: "Check/uncheck more rows across filters & sorts"
    MultiChecked --> Filtered: "Type in search or change Source dropdown"
    Filtered --> MultiChecked: "Select All checks only visible non-system matches"
    MultiChecked --> Idle: "Click Clear or uncheck last box"
    Highlighted --> ConfirmModal: "Click Delete App + Data / double-click / Delete key"
    MultiChecked --> ConfirmModal: "Click Delete Selected (N)... / Delete key"
    ConfirmModal --> MultiChecked: "Cancel (checked_keys preserved)"
    ConfirmModal --> Executing: "Click Delete Selected / Run Dry-Run"
    Executing --> Idle: "Complete -> refresh_apps() & prune deleted keys"
```

---

## Interactive Confirmation & Safe Execution Sequence

Every deletion goes through explicit confirmation, optional process shutdown, single-prompt `pkexec` privilege elevation, and unprivileged `$HOME` cleanup:

```mermaid
sequenceDiagram
    actor User
    participant Win as "AppDeleterWindow"
    participant Proc as "find_running_pids_for_apps()"
    participant Cfm as "ConfirmDeleteDialog"
    participant Prog as "ProgressDialog + Worker"
    participant Sys as "Flatpak / pkexec (Snap + APT)"
    participant Home as "User Space ($HOME / gio trash)"

    User->>Win: Check apps and click "Delete Selected (N)..."
    Win->>Proc: Scan ps + /proc/<pid>/{cgroup,cmdline}
    Win->>Cfm: Show "Do you want to delete ... and its data?" (Cancel focused)

    alt User clicks Cancel
        Cfm-->>User: Aborted — nothing touched
    else User toggles per-app/per-data checkboxes and confirms
        Cfm-->>Win: Return execution plan (apps, data items, use_trash, autoremove, stop_running)
        Win->>Prog: Launch non-blocking ProgressDialog

        opt stop_running and running PIDs exist
            Prog->>Home: Send SIGTERM to matching user PIDs and wait 0.8s
        end

        loop For each Flatpak app
            Prog->>Sys: flatpak uninstall -y --noninteractive [--delete-data] <app_id>
        end

        opt use_trash is True and Snap data selected
            Prog->>Home: gio trash ~/snap/<pkg> BEFORE snap remove
        end

        opt Any Snap or APT packages selected
            Prog->>Sys: Single pkexec /bin/bash <temp_script> (snap remove / apt-get purge / autoremove)
        end

        loop For each selected AppImage file & user data path
            alt use_trash is True
                Prog->>Home: gio trash -- <path>
            else Permanent delete
                Prog->>Home: os.unlink (file/symlink) or shutil.rmtree (dir) as normal user
            end
        end

        opt Any .desktop launcher removed
            Prog->>Home: update-desktop-database ~/.local/share/applications
        end

        Prog-->>User: Display log & completion summary; refresh app list
    end
```

---

## Privilege Boundary & Path Security Architecture

```mermaid
flowchart LR
    Plan["Confirmed Deletion Plan"] --> Split{"Split Operations by Trust Boundary"}

    Split -- "System Packages Only" --> ValidateIDs["Regex Allowlist Validation"]
    ValidateIDs -->|"VALID_FLATPAK_ID_RE"| FlatpakBin["flatpak uninstall (Polkit / User)"]
    ValidateIDs -->|"VALID_SNAP_NAME_RE & VALID_APT_NAME_RE"| TempScript["Write 0644 temp bash script"]
    TempScript --> PkexecOnce["Single pkexec /bin/bash <script> (NEVER receives $HOME paths)"]

    Split -- "User Files & Home Data Only" --> UserWorker["Current UID Worker (NEVER runs as root)"]
    UserWorker --> SafeCheck{"is_safe_user_delete_path(p)?"}
    SafeCheck -- "Outside real HOME or in PROTECTED_REL_PATHS" --> Block["Refuse & Log Error"]
    SafeCheck -- "Verified Safe" --> SymlinkCheck{"os.path.islink(p)?"}
    SymlinkCheck -- "Yes" --> UnlinkSym["os.unlink(p) only (never follow symlink target)"]
    SymlinkCheck -- "No" --> TrashOrRm{"use_trash?"}
    TrashOrRm -- "Yes" --> GioTrash["gio trash -- <path>"]
    TrashOrRm -- "No" --> RmTree["shutil.rmtree(p) or os.unlink(p)"]
```

---

## Asynchronous Disk-Size Scanner & GTK 3 Model Chain

Scanning a large Flatpak data folder (for instance a `9.5 GB` developer sandbox in `~/.var/app`) synchronously at startup would freeze the GUI for several seconds. `AppDeleterWindow` eliminates UI stalls by scanning sizes asynchronously:

```mermaid
flowchart LR
    Startup["discover_apps() finishes (~0.7s)"] --> Populate["Populate Gtk.ListStore with app sizes & '...' placeholder for data"]
    Populate --> Filter["Gtk.TreeModelFilter (_filter_visible_func: mode + source + search)"]
    Filter --> Sort["Gtk.TreeModelSort (sortable columns, numeric byte sorting)"]
    Sort --> View["Gtk.TreeView renders immediately"]

    Populate --> BgThread["Daemon Thread: _start_background_size_scan(gen)"]
    BgThread --> Walk["compute_path_size() using os.scandir() (no symlink traversal)"]
    Walk --> Cache["Store in self.size_cache[path]"]
    Cache --> IdleAdd["GLib.idle_add(_apply_data_size_update, gen, key, total)"]
    IdleAdd -->|"Updates store + checked status bar"| Filter
```

---

## Data Deletion Decision Matrix (Trash vs. Permanent)

```mermaid
flowchart TD
    Choice{"Move user data to Trash checked?"}
    Choice -- "No (Permanent Delete)" --> FPPerm["Flatpak: pass --delete-data if ~/.var/app/<id> checked"]
    Choice -- "No (Permanent Delete)" --> SNPerm["Snap: pass --purge if ~/snap/<pkg> checked (skip snapshot)"]
    Choice -- "No (Permanent Delete)" --> HomePerm["User Data / AppImage: shutil.rmtree() / os.unlink()"]

    Choice -- "Yes (Recoverable Trash)" --> FPTrash["Flatpak: omit --delete-data; move ~/.var/app/<id> via gio trash"]
    Choice -- "Yes (Recoverable Trash)" --> SNTrash["Snap: gio trash ~/snap/<pkg> BEFORE snap remove --purge"]
    Choice -- "Yes (Recoverable Trash)" --> HomeTrash["User Data / AppImage: move via gio trash -- <path>"]
```

---

## Quick Start & Installation

### Option 1: Run Directly (No Installation Needed)

```bash
git clone https://github.com/Ahmedbakr78/linux-app-deleter.git
cd linux-app-deleter
chmod +x delete-app.sh
./delete-app.sh
```

To explore safely first without modifying any apps or files:

```bash
./delete-app.sh --dry-run
```

### Option 2: Install to User Application Menu (`~/.local/bin` + Desktop Entry)

```bash
./install.sh
```

This installs for your user only (no `sudo` required):
- Executable command: `~/.local/bin/delete-app`
- Desktop menu launcher: `~/.local/share/applications/app-deleter.desktop` (appears as **App & Data Deleter**)

To uninstall the launcher cleanly:

```bash
./install.sh --uninstall
```

### System Requirements

| Component | Primary GTK 3 GUI | Zenity Checklist Fallback |
| :--- | :--- | :--- |
| **OS / Distro** | Ubuntu, Debian, Zorin OS, Pop!\_OS, Linux Mint (X11 or Wayland) | Any Linux desktop with X11 or Wayland |
| **Core Tools** | `bash`, `python3`, `ps`, optional `flatpak` / `snap` / `dpkg` / `gio` / `pkexec` | `bash`, `du`, `find`, `grep`, `pkexec`, `rm` |
| **GUI Bindings** | `python3-gi`, `gir1.2-gtk-3.0` | `zenity` (tested with Zenity `4.0.1`) |

> On Ubuntu / Zorin OS, `python3-gi` and `zenity` are normally pre-installed. If needed:
> `sudo apt-get install python3-gi gir1.2-gtk-3.0 zenity`

---

## CLI Options

| Flag | Description |
| :--- | :--- |
| *(none)* | Launches the GTK 3 GUI in **Apps** mode, or falls back to Zenity `--checklist` if GTK 3 bindings are unavailable. |
| `--all` | Starts directly in **All APT** mode showing manually installed CLI, library, and system packages alongside desktop apps. |
| `--zenity` | Forces the lightweight `zenity --list --checklist` workflow even when `python3-gi` is installed. |
| `--dry-run` | Enables **Dry-Run Simulation Mode** across both GTK 3 and Zenity: displays every command and path that would be removed without modifying anything. |
| `-h`, `--help` | Prints CLI usage instructions and exits with status `0`. |

---

## View Modes, Multi-Selector & Keyboard Shortcuts

### View Modes (Header Segmented Bar)

1. **Apps** *(default)*: Displays desktop applications across **Flatpak**, **Snap**, **APT**, and **AppImage / Local Apps**. Filters out base/runtime snaps (`core24`, `gnome-*`, `mesa-*`, `bare`, `snapd`) and hidden/internal `.desktop` helpers (`NoDisplay=true`).
2. **All APT**: Shows all manually installed APT packages (`apt-mark showmanual`) plus APT desktop apps—ideal for removing CLI tools or packages without `.desktop` launchers.
3. **Leftover Data**: Surfaces orphaned data directories in `~/.var/app/*` (uninstalled Flatpaks), `~/snap/*` (uninstalled Snaps), and broken `.desktop` files in `~/.local/share/applications/` whose target files inside `$HOME` no longer exist.

### Multi-Selector Guide

1. **Click checkboxes (`✓`)** next to any number of applications across any source (e.g. a Flatpak + a Snap + two AppImages).
2. **Search + Select All**: Filter with the search box or Source dropdown (`Flatpak`, `Snap`, `APT (.deb)`, `AppImage / Local`), then click **Select All** (`Ctrl+A`) to check every visible non-system match.
3. **Clear**: Click **Clear** to uncheck all selections across all filters.
4. **Highlight Fallback**: If no checkboxes are ticked, simply clicking row(s) or double-clicking a single row lets you delete right away.
5. **Confirm Per Path**: Inside `ConfirmDeleteDialog`, use **Select All Data** or **App Only (No Data)** or toggle individual checkboxes for every config/cache folder before clicking **Delete Selected**.

### Keyboard Shortcuts

| Shortcut | Action |
| :--- | :--- |
| `Ctrl+F` | Focus the search entry |
| `Ctrl+A` | Check all visible non-system rows (when list is focused) |
| `Space` | Toggle checkboxes on currently highlighted row(s) |
| `Delete` | Open confirmation dialog for checked (or highlighted) apps |
| `Double-click` / `Enter` | Open confirmation dialog (or check an unchecked row when multi-selecting) |
| `F5` or `Ctrl+R` | Rescan all applications, data paths, and disk sizes |
| `Esc` | Clear the active search filter |

---

## Per-Engine Uninstall & Cleanup Behavior

| Engine | App Removal Action | Data & Launcher Paths Checked |
| :--- | :--- | :--- |
| **Flatpak** | `flatpak uninstall -y --noninteractive --<system\|user> [--delete-data] <id>` | Primary: `~/.var/app/<id>`. Optional (unchecked by default): matching host folders in `~/.config`, `~/.local/share`, `~/.cache`, `KNOWN_DATA_HINTS`, or `~/.<token>`. |
| **Snap** | `pkexec snap remove [--purge] --terminate <name>` | Primary: `~/snap/<name>`. Shared hints like `~/.mozilla` (pre-checked only if no native/Flatpak Firefox exists). |
| **APT (`.deb`)** | `pkexec apt-get purge -y <pkg...>` (+ optional `apt-get autoremove --purge -y`) | Exact matches in `~/.config`, `~/.local/share`, `~/.cache`, `~/.local/state`, `~/.config/*rc`, `KNOWN_DATA_HINTS`, and `~/.<token>` (len >= 4). System `/etc` files purged by `apt-get purge`. |
| **AppImage / Local** | Deletes `.AppImage` (or `~/Applications/<AppDir>` bundle), `.desktop`, and sidecar icon | Same home data/config/cache matching as APT, stripping hash suffixes (e.g. `stacer.appimage_e99485e` -> `stacer`). |
| **Leftover Data** | *(No package uninstall)* | Removes orphaned `~/.var/app/<id>`, `~/snap/<name>`, or broken `~/.local/share/applications/*.desktop` file, then refreshes desktop database. |

---

## Safety Guarantees & Protected Paths

`linux-app-deleter` is built defensively so a single misclick or tricky app name cannot damage your personal files or operating system:

- **`is_safe_user_delete_path()` Barrier**: Every home-directory target is normalized and checked against `os.path.realpath(os.path.expanduser("~"))` and `PROTECTED_REL_PATHS`, refusing:
  - `$HOME` itself, `Desktop`, `Documents`, `Downloads`, `Music`, `Pictures`, `Videos`, `Public`, `Templates`
  - Root XDG folders (`.config`, `.local`, `.local/share`, `.local/state`, `.local/bin`, `.cache`, `.var`, `.var/app`, `snap`, `AppImages`, `Applications`)
  - Sensitive user stores (`.ssh`, `.gnupg`, `.pki`, `.local/share/keyrings`, `.local/share/applications`, `.local/share/Trash`, `.config/dconf`, `.config/gtk-3.0`, `.config/gtk-4.0`, `.config/pulse`, `.config/systemd`, `.config/autostart`, `.bashrc`, `.profile`, `.zshrc`)
- **Symlink Protection**: Both `compute_path_size()` and `_delete_user_path()` never recursively follow symlink roots (`os.path.islink()` unlinks only the symlink itself).
- **Generic WMClass Guard (`GENERIC_WM_CLASSES`)**: PWAs and Electron wrappers often declare `StartupWMClass=chromium-browser` or `electron`. Those generic classes are excluded from folder matching so removing a web-app launcher never touches `~/.config/chromium`.
- **Critical OS Package Warnings**: Packages flagged `Essential: yes`, `Priority: required|important`, or listed in `CRITICAL_APT_EXACT` / `CRITICAL_APT_PREFIXES` (`systemd`, `apt`, `dpkg`, `gnome-shell`, `zorin-os-*`, `linux-image-*`, etc.) are labeled `[system]`, skipped by **Select All**, and display a red warning banner if selected manually.

Read the full specification in [docs/SAFETY.md](docs/SAFETY.md).

---

## Comparison with Other Linux Cleanup Tools

| Feature | Linux App & Data Deleter | GNOME Software | Synaptic | Warehouse (Flatpak) | Raw `apt purge` / `rm` |
| :--- | :---: | :---: | :---: | :---: | :---: |
| Handles Flatpak + Snap + APT + AppImage together | **Yes** | Partial (no AppImage) | APT only | Flatpak only | Separate commands |
| Finds `~/.config`, `~/.cache`, `~/.local/share`, `*rc` & `.desktop` | **Yes** | No | No | Flatpak `~/.var/app` only | Manual |
| Detects orphaned leftover app data & broken launchers | **Yes** | No | Residual `/etc` only | Leftover `~/.var/app` | Manual |
| Checkbox multi-selector + Search-Select All | **Yes** | No | Multi-mark | Yes | No |
| Per-folder checkboxes + live size calculation | **Yes** | No | No | Limited | No |
| Optional Move to Trash (`gio trash`) + `--dry-run` | **Yes** | No | No | Trash option | `--dry-run` in apt only |
| Works in terminal fallback (`--zenity`) & single `.sh` file | **Yes** | GUI app | GUI app | Flatpak GUI | CLI only |

---

## Documentation Index

- **[Architecture Deep Dive](docs/ARCHITECTURE.md)** — Class diagrams, launcher dispatch, async background size scanner, `TreeModelFilter` model chain, `pkexec` script batching, and Zenity architecture.
- **[Package Engines & Data Matching](docs/PACKAGE_ENGINES.md)** — Technical internals of Flatpak, Snap, APT, AppImage/Local, and Leftover discovery, plus how home data correlation avoids collisions.
- **[Usage & Multi-Selector Guide](docs/USAGE.md)** — Step-by-step guide to all 3 views, multi-selecting, inspecting data folders, confirmation options, Trash mode, and `--dry-run`.
- **[Safety & Security Model](docs/SAFETY.md)** — Complete threat model, `PROTECTED_REL_PATHS`, `CRITICAL_APT_*`, regex validation, and privilege isolation.
- **[Changelog](CHANGELOG.md)** — Version history and release notes.
- **[Contributing Guide](CONTRIBUTING.md)** — Local test setup, ShellCheck, and PR checklist.
- **[Security Policy](SECURITY.md)** — Security guarantees and vulnerability reporting.
- **[Live Website](https://ahmedbakr78.github.io/linux-app-deleter/)** — GitHub Pages landing page with interactive multi-selector and confirmation simulator.

---

## Troubleshooting & FAQ

**1. How can I test what will be deleted without touching anything?**
Run `./delete-app.sh --dry-run` (or `./delete-app.sh --zenity --dry-run`). Every command and user data path is printed cleanly in the simulation log with zero changes to your disk or packages.

**2. Why does a Flatpak app show host `~/.config/...` folders unchecked by default?**
Flatpak apps normally store their config and cache inside `~/.var/app/<app-id>`. If an older native package or a Flatpak with `--filesystem=home` created `~/.config/<app>`, `delete-app.sh` surfaces it **unchecked** with a warning note so you never accidentally delete a native install's configuration unless you explicitly check it.

**3. Why am I only asked for my password once when deleting multiple APT and Snap apps?**
Privileged operations (`snap remove` and `apt-get purge`) are validated against strict identifier regexes and combined into a single temporary shell script invoked once through `pkexec`, avoiding repeated authentication prompts. User `$HOME` deletions run separately under your normal UID.

**4. What happens if I delete an app while it is currently running?**
`find_running_pids_for_apps()` checks `/proc` and cgroup scopes before opening `ConfirmDeleteDialog`. If active processes are found, a yellow banner appears with a pre-checked option to close them cleanly (`SIGTERM`) before uninstalling.

**5. Why did `Select All` skip some entries in `All APT` mode?**
Packages marked `[system]` (`Essential`, `Priority: required/important`, kernels, `systemd`, `gnome-shell`, `zorin-os-*`, etc.) are automatically skipped by **Select All** (`Ctrl+A`) to prevent accidental OS breakage. You can still check individual items manually if truly intended.

---

## Contributing & License

Contributions, bug reports, and pull requests are welcome! See [CONTRIBUTING.md](CONTRIBUTING.md) for local setup and test commands.

Released under the **MIT License** — see [LICENSE](LICENSE).
