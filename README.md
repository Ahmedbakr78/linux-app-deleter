<p align="center">
  <img src="docs/assets/logo-rounded.png" alt="Linux App &amp; Data Deleter Rounded Logo" width="128" height="128">
</p>

<p align="center">
  <img src="docs/assets/banner.svg" alt="Linux App &amp; Data Deleter Banner" width="100%">
</p>

<h1 align="center">Linux App &amp; Data Deleter</h1>

<p align="center">
  <strong>Ultra-fast, free, zero-dependency Linux GUI uninstaller (<code>.deb</code> + single-file <code>.sh</code>) — removes Flatpak, Snap, APT, and AppImage apps together with all user data, configs, caches, launchers, and leftover folders, featuring White (Light) &amp; Dark modes, Cache Sweeper, Details Inspector, 24 built-in features, and mandatory confirmation.</strong>
</p>

<p align="center">
  <a href="https://ahmedbakr78.github.io/linux-app-deleter/"><img src="https://img.shields.io/badge/Website-GitHub%20Pages-2563eb?style=for-the-badge&logo=githubpages&logoColor=white" alt="Website"></a>
  <a href="https://github.com/Ahmedbakr78/linux-app-deleter/releases"><img src="https://img.shields.io/github/v/release/Ahmedbakr78/linux-app-deleter?style=for-the-badge&color=16a34a" alt="Latest Release"></a>
  <a href="https://github.com/Ahmedbakr78/linux-app-deleter/actions/workflows/ci.yml"><img src="https://img.shields.io/github/actions/workflow/status/Ahmedbakr78/linux-app-deleter/ci.yml?branch=main&style=for-the-badge&label=CI" alt="CI Status"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-AGPL--3.0-f59e0b?style=for-the-badge" alt="AGPL-3.0 License"></a>
  <img src="https://img.shields.io/badge/Themes-Light%20%26%20Dark-0ea5e9?style=for-the-badge" alt="Light and Dark Themes">
  <img src="https://img.shields.io/badge/Install-.deb%20%7C%20curl%20%7C%20.sh-ec4899?style=for-the-badge" alt="Install Options">
  <img src="https://img.shields.io/badge/Platform-Wayland%20%26%20X11-6366f1?style=for-the-badge&logo=linux&logoColor=white" alt="Wayland and X11">
</p>

---

## Table of Contents

- [Overview](#overview)
- [Why Linux App & Data Deleter?](#why-linux-app--data-deleter)
- [Install Options (Native `.deb` vs. Flatpak vs. `.sh`)](#install-options-native-deb-vs-flatpak-vs-sh)
- [Complete 24-Feature Catalog](#complete-24-feature-catalog)
- [System Architecture & Parallel Pipeline](#system-architecture--parallel-pipeline)
- [Multi-Source Discovery & Cache Correlation](#multi-source-discovery--cache-correlation)
- [Home Data Correlation & Collision-Avoidance Engine](#home-data-correlation--collision-avoidance-engine)
- [Light (White) & Dark Theme Engine Pipeline](#light-white--dark-theme-engine-pipeline)
- [Multi-Selector State Machine](#multi-selector-state-machine)
- [Inspector Side-Panel & Running Process Flow](#inspector-side-panel--running-process-flow)
- [Interactive Confirmation & Safe Execution Sequence](#interactive-confirmation--safe-execution-sequence)
- [Privilege Boundary & Path Security Architecture](#privilege-boundary--path-security-architecture)
- [4-Worker 64-Bit Asynchronous Disk-Size Scanner](#4-worker-64-bit-asynchronous-disk-size-scanner)
- [Trash vs. Permanent & Cache-Only Decision Matrix](#trash-vs-permanent--cache-only-decision-matrix)
- [Debian Package & Installation Hierarchy](#debian-package--installation-hierarchy)
- [CLI Options, Configuration Schema & Shortcuts](#cli-options-configuration-schema--shortcuts)
- [Audit Report Export Specifications (JSON / CSV / Markdown)](#audit-report-export-specifications-json--csv--markdown)
- [Safety Guarantees, Protected Paths & Critical Packages](#safety-guarantees-protected-paths--critical-packages)
- [Comparison with Other Linux Cleanup Tools](#comparison-with-other-linux-cleanup-tools)
- [Documentation Index](#documentation-index)
- [Troubleshooting & FAQ](#troubleshooting--faq)
- [Contributing & License](#contributing--license)

---

## Overview

**Linux App & Data Deleter** (`delete-app` / `delete-app.sh`) is an ultra-fast, native desktop application built for Ubuntu, Debian, Zorin OS, Linux Mint, and Pop!\_OS (supporting both **Wayland** and **X11** sessions). It runs either as a rich **GTK 3** application or via a **Zenity 4 `--checklist`** fallback, with **zero third-party Python `pip` dependencies**.

Modern Linux systems install applications from multiple independent package managers at once: **APT (`.deb`)**, **Flatpak**, **Snap**, and portable **AppImages / local bundles**. Uninstalling an app through standard tools almost always leaves behind configuration trees, caches, sandbox folders, snapshots, or orphaned desktop shortcuts.

**Linux App & Data Deleter** discovers all installed software and all associated user files in parallel, scans disk usage asynchronously across 4 worker threads, lets you inspect or multi-select any combination of apps or caches, and **always asks explicit confirmation** before deleting anything.

> Interactive project website & live simulator: **[https://ahmedbakr78.github.io/linux-app-deleter/](https://ahmedbakr78.github.io/linux-app-deleter/)**

---

## Why Linux App & Data Deleter?

| Ecosystem | Binary / Package Location | What Standard Removal Leaves Behind | How `delete-app` Solves It |
| :--- | :--- | :--- | :--- |
| **Flatpak** | `/var/lib/flatpak` or `~/.local/share/flatpak` | `~/.var/app/<app-id>` (often **hundreds of MB to 10+ GB**), unused runtimes, and host `~/.config` folders created with home permissions | Runs `flatpak uninstall --delete-data` (or moves `~/.var/app/<id>` to Trash first when Trash is enabled), flags host folders safely, and provides an **Unused Flatpak Runtimes** cleaner |
| **Snap** | `/var/lib/snapd/snaps/*.snap` | Compressed backup snapshots on disk unless `--purge` is passed, plus shared configs like `~/.mozilla` | Runs `snap remove --purge --terminate` (or preserves a snapshot if you uncheck `~/snap/<pkg>`, or trashes `~/snap/<pkg>` first when Trash is active) |
| **APT (`.deb`)** | `/usr/bin`, `/usr/share`, `/etc` | `/etc` system configs on `apt remove`, unused dependencies, and **all** user files in `~/.config`, `~/.local/share`, `~/.cache`, and KDE `*rc` files | Batches `apt-get purge -y` (+ optional `autoremove --purge`) into one `pkexec` prompt and cleans correlated user directories and `*rc` files |
| **AppImage & Local** | `~/AppImages`, `~/Applications`, `~/.local/bin` | Orphan `.desktop` shortcuts in `~/.local/share/applications`, Gear Lever sidecar `.icons`, and reverse-DNS config dirs like `~/.config/net.imput.helium` | Removes the AppImage or dedicated `~/Applications/<App>` folder, `.desktop` launcher, sidecar icon, and correlated user data |
| **Already Removed** | *(App uninstalled earlier)* | Orphaned `~/.var/app/<id>`, leftover `~/snap/<name>`, and broken `.desktop` launchers pointing to deleted executables | Dedicated **Leftovers** tab automatically detects and removes orphaned data and broken launchers |

---

## Install Options (Native `.deb` vs. Flatpak vs. `.sh`)

### Why Native `.deb` + `install.sh` Was Chosen as the Best Primary Format
A Linux uninstaller needs unrestricted host visibility to query `dpkg-query`, `apt-get`, `snap`, `flatpak`, `/proc/<pid>`, `pkexec`, and `$HOME` configuration directories. A **native `.deb` package** (`linux-app-deleter_2.1.0_all.deb` — only ~42 KB, zero runtime overhead) integrates natively with Ubuntu/Zorin Software Center and `apt`, includes the rounded PNG icon suite and validated AppStream `.metainfo.xml`, and works without Flatpak `bwrap` sandbox barriers. For reference and downstream builders, a Flathub-compatible Flatpak manifest is also included in [`packaging/flatpak/`](packaging/flatpak/io.github.ahmedbakr78.LinuxAppDeleter.yml).

### Option 1: Install Native `.deb` Package (Recommended)
Download `linux-app-deleter_2.1.0_all.deb` from **[GitHub Releases](https://github.com/Ahmedbakr78/linux-app-deleter/releases/latest)** and double-click it in your Software app, or run:

```bash
curl -LO https://github.com/Ahmedbakr78/linux-app-deleter/releases/download/v2.1.0/linux-app-deleter_2.1.0_all.deb
sudo apt install ./linux-app-deleter_2.1.0_all.deb
delete-app
```

### Option 2: One-Line User Install (No `sudo` Required)
```bash
curl -fsSL https://raw.githubusercontent.com/Ahmedbakr78/linux-app-deleter/main/install.sh | bash
```
Installs `~/.local/bin/delete-app`, the 5 rounded hicolor PNG icons (`48px`–`512px`), and `~/.local/share/applications/io.github.ahmedbakr78.LinuxAppDeleter.desktop`. Remove anytime with `./install.sh --uninstall`.

### Option 3: Run Standalone Script Directly (Zero Install)
```bash
git clone https://github.com/Ahmedbakr78/linux-app-deleter.git
cd linux-app-deleter
chmod +x delete-app.sh
./delete-app.sh --dry-run
```

---

## Complete 24-Feature Catalog

All 24 features are built directly into the app—100% free, offline-capable, zero-emoji UI with native GTK symbolic icon buttons—and browseable inside the in-app **Features** window (`FeaturesDialog`):

| Category | # | Feature | Details |
| :--- | :-: | :--- | :--- |
| **Discovery** | 1 | **Flatpak System & User Engine** | Scans both system-wide and user Flatpaks, sandbox `~/.var/app/<id>`, and host config folders. |
| **Discovery** | 2 | **Snap Engine + Base Filter** | Isolates desktop Snaps from runtime bases (`core*`, `gnome-*`, `mesa-*`, `bare`, `snapd`). |
| **Discovery** | 3 | **APT Desktop & Manual Packages** | Batched `dpkg -S` + `dpkg-query` across desktop launchers and manual CLI packages (`All APT`). |
| **Discovery** | 4 | **AppImage & Portable Bundles** | Finds `*.AppImage`, dedicated `~/Applications/<App>` folders, `.desktop` files, and sidecar icons. |
| **Discovery** | 5 | **Leftover / Orphan Data Scanner** | Detects uninstalled `~/.var/app/*`, `~/snap/*`, and broken local `.desktop` shortcuts. |
| **Cleaners** | 6 | **Cache Sweeper Mode (`Caches`)** | Wipes only cache folders (`~/.cache/*`, sandbox & snap caches) while keeping apps installed. |
| **Cleaners** | 7 | **Unused Flatpak Runtimes** | Previews and cleans orphaned Flatpak runtimes/SDKs (`flatpak uninstall --unused`). |
| **Cleaners** | 8 | **APT Autoremove & Package Cache** | Purges orphaned APT dependencies (`autoremove --purge`) and clears `/var/cache/apt/archives`. |
| **Selection** | 9 | **Checkbox Multi-Selector** | Toggle multiple apps via `Select` checkboxes, `Select All` (`Ctrl+A`), `Space`, and `Clear`. |
| **Selection** | 10 | **App-Only vs. Data-Only Control** | Toggle individual app checkboxes and individual folder checkboxes independently in confirmation. |
| **Selection** | 11 | **Hide System Packages Filter** | One-click toggle to hide `[system]` OS and runtime packages from the table. |
| **Safety** | 12 | **Mandatory Confirmation Modal** | Always asks *"Do you want to delete ...?"* with **Cancel** focused by default. |
| **Safety** | 13 | **Recoverable Trash Mode (`gio`)** | Optional `gio trash` mode so user data folders and AppImages can be restored from Trash. |
| **Safety** | 14 | **Live Dry-Run Toggle** | Switch Dry-Run simulation mode on/off in the HeaderBar without restarting. |
| **Safety** | 15 | **Protected Home Path Guard** | `is_safe_user_delete_path()` blocks `~`, `.config`, `Documents`, `.ssh`, and symlink roots. |
| **Safety** | 16 | **Running App Process Guard** | Inspects `/proc` and cgroups for live processes and offers clean `SIGTERM` stop before deletion. |
| **Speed** | 17 | **Parallel 5-Thread Discovery** | Queries Flatpak, Snap, APT, AppImage, and Home folders concurrently (`~0.3s` scan). |
| **Speed** | 18 | **4-Worker Async Disk Sizer** | Scans multi-GB sandboxes in 4 background threads with 64-bit (`GObject.TYPE_INT64`) columns. |
| **UI & Workflow** | 19 | **White (Light) & Dark Themes** | Instant Light/Dark HeaderBar toggle (`--light` / `--dark`) persisted to `settings.json`. |
| **UI & Workflow** | 20 | **Collapsible Details Inspector** | Side panel showing footprint totals, running PIDs, and per-path **Open** / **Wipe** actions. |
| **UI & Workflow** | 21 | **Quick Sort Presets** | One-click sorting by Name (A-Z), Largest Data, Largest App, Checked First, or Source. |
| **UI & Workflow** | 22 | **Audit Report Export** | Exports complete app & disk inventory to **JSON**, **CSV**, or **Markdown**. |
| **UI & Workflow** | 23 | **Reverse-DNS & KDE `*rc` Matching** | Detects `~/.config/net.imput.*` and `~/.config/*rc` files while guarding generic `StartupWMClass`. |
| **UI & Workflow** | 24 | **Zenity 4 Checklist Fallback** | Full `--zenity` checklist workflow for minimal systems without PyGObject GTK 3. |

---

## System Architecture & Parallel Pipeline

```mermaid
flowchart TB
    Start["Launch delete-app / delete-app.sh (--light, --dark, --all, --dry-run, --zenity)"] --> DisplayCheck{"DISPLAY or WAYLAND_DISPLAY set?"}
    DisplayCheck -- "No" --> ErrExit["Write display error to stderr and exit 1"]
    DisplayCheck -- "Yes" --> Backend{"--zenity == 0 and python3 + Gtk 3.0 available?"}

    Backend -- "No" --> ZenityUI["run_zenity_fallback (Zenity --checklist)"]
    Backend -- "Yes" --> GTKApp["AppDeleterWindow (GTK 3 + Rounded PNG Logo + Light/Dark Engine)"]

    subgraph ParallelPool ["5-Thread Parallel Discovery Pool"]
        T1["_fetch_flatpak_raw()"]
        T2["_fetch_snap_raw()"]
        T3["_fetch_apt_raw()"]
        T4["_fetch_local_raw()"]
        T5["scan_home_data_dirs()"]
    end

    GTKApp --> ParallelPool
    ParallelPool --> Correlate["attach_user_data_paths() + precompute search_blob"]
    Correlate --> Model["Gtk.ListStore (64-bit sizes) -> TreeModelFilter -> TreeModelSort"]
    Correlate --> Sizer["4-Worker ThreadPoolExecutor (_start_background_size_scan)"]
    Sizer -->|"Batched GLib.idle_add"| Model
    Model --> UI["TreeView + Stats Strip + Collapsible Inspector + Tools + Features Hub"]
    UI --> Confirm["ConfirmDeleteDialog (Per-App & Per-Path Checkboxes)"]
    Confirm --> Worker["ProgressDialog + Privileged/User Worker"]
```

---

## Multi-Source Discovery & Cache Correlation

```mermaid
flowchart LR
    FP["Flatpak Engine"] --> FPCache["~/.var/app/<id> + internal /cache"]
    SN["Snap Engine"] --> SNCache["~/snap/<name> + /common/.cache"]
    APT["APT Engine (dpkg -S + dpkg-query)"] --> APTCache["~/.config, ~/.local/share, ~/.cache, *rc"]
    APP["AppImage & Local Engine"] --> APPCache["Executable / App Bundle + .desktop + .icons + ~/.config"]
    LEFT["Leftover Data Engine"] --> Orphan["Uninstalled ~/.var/app, ~/snap & broken .desktop"]

    FPCache & SNCache & APTCache & APPCache --> Modes{"Active View Mode?"}
    Orphan --> Modes
    Modes -- "Apps" --> V1["Desktop Apps"]
    Modes -- "All APT" --> V2["Manual CLI & System Packages"]
    Modes -- "Caches" --> V3["Cache Sweeper (Keep Apps Installed)"]
    Modes -- "Leftovers" --> V4["Orphan Folders & Broken Launchers"]
```

---

## Home Data Correlation & Collision-Avoidance Engine

```mermaid
flowchart TD
    HomeDirs["scan_home_data_dirs()"] --> Exact["Index ~/.config, ~/.local/share, ~/.cache, ~/.local/state"]
    HomeDirs --> RDNS["Index reverse-DNS folder tails (net.imput.helium -> helium)"]
    HomeDirs --> RCFiles["Index KDE *rc config files (akregatorrc -> akregator)"]

    Meta["App Identifiers"] --> WMGuard{"StartupWMClass in GENERIC_WM_CLASSES?"}
    WMGuard -- "Yes (chromium-browser, electron)" --> SkipWM["Skip WMClass to protect ~/.config/chromium"]
    WMGuard -- "No" --> Tokens["_normalized_tokens() (strip GENERIC_TOKENS)"]

    Tokens --> TypeCheck{"App Source?"}
    TypeCheck -- "Flatpak" --> FPPrimary["Pre-check ~/.var/app/<id>; leave host ~/.config unchecked"]
    TypeCheck -- "Snap" --> SNPrimary["Pre-check ~/snap/<name>; guard shared ~/.mozilla"]
    TypeCheck -- "APT / AppImage" --> NativePrimary["Pre-check exact matches & ~/.<token> (len >= 4)"]

    FPPrimary & SNPrimary & NativePrimary --> Guard{"is_safe_user_delete_path()?"}
    Guard -- "Protected or outside HOME" --> Block["Reject path"]
    Guard -- "Safe" --> Attach["Attach DataPathItem & CachePathItem"]
```

---

## Light (White) & Dark Theme Engine Pipeline

```mermaid
flowchart LR
    Boot["App Startup"] --> CLITheme{"--light or --dark CLI flag?"}
    CLITheme -- "Yes" --> Apply["Call _apply_theme(mode)"]
    CLITheme -- "No" --> LoadCfg["Read ~/.config/linux-app-deleter/settings.json"]
    LoadCfg --> Apply

    Apply --> Pref["Set gtk-application-prefer-dark-theme"]
    Apply --> SwapCSS["Remove old Gtk.CssProvider & load LIGHT_THEME_CSS or DARK_THEME_CSS"]
    SwapCSS --> ReMarkup["Re-render Pango row markup contrast + Inspector panel"]
    ReMarkup --> SaveCfg["Persist theme choice to settings.json"]
```

---

## Multi-Selector State Machine

```mermaid
stateDiagram-v2
    [*] --> Idle: "Window ready (checked_keys empty)"
    Idle --> Highlighted: "Click or Shift/Ctrl-click row(s)"
    Idle --> MultiChecked: "Click Select checkbox / Select All / Ctrl+A"
    Highlighted --> MultiChecked: "Press Space or click Select checkbox"
    MultiChecked --> Filtered: "Search or filter by Source / Hide System"
    Filtered --> MultiChecked: "Select All checks visible non-system rows"
    MultiChecked --> Idle: "Click Clear or uncheck last box"
    Highlighted --> ConfirmPrompt: "Delete / Sweep Cache / Double-click"
    MultiChecked --> ConfirmPrompt: "Delete Selected (N) / Sweep Caches (N)"
    ConfirmPrompt --> MultiChecked: "Cancel (checks preserved)"
    ConfirmPrompt --> Executing: "Confirm (Delete, Wipe Data, or Sweep Cache)"
    Executing --> Idle: "Refresh & prune completed items"
```

---

## Inspector Side-Panel & Running Process Flow

```mermaid
flowchart TD
    Select["Row Selected in TreeView"] --> CheckShow{"Inspector Visible?"}
    CheckShow -- "No" --> Skip["Defer rendering until toggled on"]
    CheckShow -- "Yes" --> Render["Render Rounded/App Icon, Sizes (App, Data, Cache, Total)"]
    Render --> ProcScan["find_running_pids_for_apps([app]) via /proc/pid/cgroup & cmdline"]
    ProcScan -- "Running PIDs > 0" --> ShowStop["Show 'Running: N process(es)' + Stop App (SIGTERM) button"]
    ProcScan -- "Not running" --> Actions["Render Wipe Data Only, Sweep Cache & per-path Open Folder buttons"]
    ShowStop --> Actions
```

---

## Interactive Confirmation & Safe Execution Sequence

```mermaid
sequenceDiagram
    actor User
    participant Win as "AppDeleterWindow"
    participant Cfm as "ConfirmDeleteDialog"
    participant Prog as "ProgressDialog + Worker"
    participant Sys as "Flatpak / single pkexec batch"
    participant Home as "User Space ($HOME / gio trash)"

    User->>Win: Select items and click Delete / Sweep Cache
    Win->>Cfm: Show confirmation modal (Cancel focused by default)

    alt User clicks Cancel
        Cfm-->>User: Aborted with zero changes
    else User confirms plan
        Cfm-->>Win: Plan (uninstall_apps, delete_items, use_trash, autoremove, stop_running)
        Win->>Prog: Stream logs live

        opt stop_running enabled
            Prog->>Home: Send SIGTERM to running user PIDs
        end

        loop Flatpaks (if uninstalling)
            Prog->>Sys: flatpak uninstall -y --noninteractive [--delete-data] <id>
        end

        opt Snap or APT removals selected
            Prog->>Sys: Single pkexec /bin/bash script (snap remove / apt-get purge / autoremove)
        end

        loop User data, cache, or AppImage items
            alt Move to Trash enabled
                Prog->>Home: gio trash -- <path>
            else Permanent delete
                Prog->>Home: os.unlink / shutil.rmtree as current UID
            end
        end

        Prog-->>User: Show summary & refresh list
    end
```

---

## Privilege Boundary & Path Security Architecture

```mermaid
flowchart LR
    Plan["Confirmed Plan"] --> Split{"Split by Trust Boundary"}
    Split -- "System Packages" --> Regex["Regex Allowlist (VALID_APT_NAME_RE / VALID_SNAP_NAME_RE)"]
    Regex --> SinglePkexec["Single pkexec /bin/bash script (NEVER receives $HOME paths)"]
    Split -- "User Files & Caches" --> UIDWorker["Unprivileged Current UID Worker"]
    UIDWorker --> SafePath{"is_safe_user_delete_path()?"}
    SafePath -- "Unsafe" --> Refuse["Refuse & Log Error"]
    SafePath -- "Safe" --> SymGuard{"os.path.islink()?"}
    SymGuard -- "Yes" --> UnlinkSym["os.unlink() symlink only"]
    SymGuard -- "No" --> TrashOrRm["gio trash or shutil.rmtree"]
```

---

## 4-Worker 64-Bit Asynchronous Disk-Size Scanner

```mermaid
flowchart LR
    FastStart["5-Thread Parallel Discovery (~0.3s)"] --> Render["Populate Gtk.ListStore with GObject.TYPE_INT64 (>2 GiB safe)"]
    Render --> Pool["4-Worker ThreadPoolExecutor"]
    Pool --> Scan["compute_path_size() via os.scandir() (no symlink follow)"]
    Scan --> Batch["Batch every 12 items via GLib.idle_add(_apply_batch_size_updates)"]
    Batch --> LiveUI["Updates Data Size, Stats Strip, Inspector & Status Bar"]
```

---

## Trash vs. Permanent & Cache-Only Decision Matrix

```mermaid
flowchart TD
    Mode{"Action Type?"}
    Mode -- "Sweep Cache Only" --> KeepApp["Apps stay installed; remove only cache_paths (Trash or Permanent)"]
    Mode -- "Wipe Data Only" --> KeepApp2["Apps stay installed; remove selected data_paths"]
    Mode -- "Full Delete App + Data" --> TrashCheck{"Move to Trash?"}
    TrashCheck -- "Yes" --> TrashPath["Omit flatpak --delete-data; trash ~/snap before snap remove; gio trash all user paths"]
    TrashCheck -- "No" --> PermPath["flatpak --delete-data + snap remove --purge + apt-get purge + rm user paths"]
```

---

## Debian Package & Installation Hierarchy

```mermaid
flowchart TB
    Repo["linux-app-deleter Repository"] --> BuildDeb["packaging/build-deb.sh 2.1.0"]
    BuildDeb --> DebPkg["dist/linux-app-deleter_2.1.0_all.deb"]
    DebPkg --> Bin["/usr/bin/delete-app"]
    DebPkg --> Desk["/usr/share/applications/io.github.ahmedbakr78.LinuxAppDeleter.desktop"]
    DebPkg --> Icons["/usr/share/icons/hicolor/{48,64,128,256,512}/apps/...png (Rounded Logo)"]
    DebPkg --> Meta["/usr/share/metainfo/io.github.ahmedbakr78.LinuxAppDeleter.metainfo.xml"]
    DebPkg --> Docs["/usr/share/doc/linux-app-deleter/{README.md,copyright}"]
```

---

## CLI Options, Configuration Schema & Shortcuts

### CLI Options

| Flag | Description |
| :--- | :--- |
| *(none)* | Launches GTK 3 GUI in **Apps** mode using saved Light/Dark theme preference. |
| `--light` | Forces **White (Light) Mode** on launch. |
| `--dark` | Forces **Dark Mode** on launch. |
| `--all` | Starts directly in **All APT** mode. |
| `--dry-run` | Simulates all actions without modifying packages or files. |
| `--zenity` | Forces lightweight `zenity --list --checklist` UI. |
| `-h`, `--help` | Displays CLI usage summary and exits. |

### Persisted Settings (`~/.config/linux-app-deleter/settings.json`)

```json
{
  "theme": "light",
  "show_inspector": true
}
```
Protected inside `PROTECTED_REL_PATHS` so cleaning other applications never wipes your Deleter settings.

### Keyboard Shortcuts

| Shortcut | Action |
| :--- | :--- |
| `Ctrl+F` | Focus the instant search bar |
| `Ctrl+A` | Check all visible non-system rows |
| `Space` | Toggle checkboxes on currently highlighted row(s) |
| `Delete` | Open confirmation dialog for checked/highlighted items |
| `F5` or `Ctrl+R` | Rescan all packages, caches, leftovers, and disk sizes |
| `Esc` | Clear the active search query |

---

## Audit Report Export Specifications (JSON / CSV / Markdown)

Clicking **Export** in the bottom bar or **Tools** dialog writes your full installed app and user-data footprint in three formats:
- **JSON (`*.json`)**: Array of objects with `name`, `pkg_id`, `source`, `is_system`, `app_size_bytes`, `data_size_bytes`, `cache_size_bytes`, and `data_paths`.
- **CSV (`*.csv`)**: Spreadsheet-ready columns (`Name, Package ID, Source, System, App Bytes, Data Bytes, Cache Bytes, Data Paths`).
- **Markdown (`*.md`)**: Formatted Markdown summary table suitable for GitHub issues, audits, or cleanup checklists.

---

## Safety Guarantees, Protected Paths & Critical Packages

- **Protected Home Paths (`PROTECTED_REL_PATHS`)**: Explicitly forbids deleting `~`, `Desktop`, `Documents`, `Downloads`, `Music`, `Pictures`, `Videos`, `Public`, `Templates`, `.config`, `.local`, `.local/share`, `.local/state`, `.local/bin`, `.cache`, `.var`, `.var/app`, `snap`, `AppImages`, `Applications`, `.ssh`, `.gnupg`, `.pki`, `.local/share/keyrings`, `.local/share/applications`, `.local/share/Trash`, `.config/dconf`, `.config/gtk-3.0`, `.config/gtk-4.0`, `.config/pulse`, `.config/systemd`, or `.config/linux-app-deleter`.
- **Symlink Guard**: Never recurses through symlinked roots during sizing or deletion.
- **Generic WMClass Filter**: `GENERIC_WM_CLASSES` (`chromium-browser`, `google-chrome`, `electron`, `firefox`, `mozilla`, etc.) prevents web-app launchers from claiming `~/.config/chromium`.
- **Critical OS Warnings**: System packages (`Essential`, `Priority: required|important`, `systemd`, `gnome-shell`, `zorin-os-*`, `linux-image-*`) are tagged `[system]`, skipped by **Select All**, and display a prominent red warning inside confirmation.

---

## Comparison with Other Linux Cleanup Tools

| Feature | Linux App & Data Deleter | GNOME Software | Synaptic | Warehouse | Raw CLI (`apt`/`rm`) |
| :--- | :---: | :---: | :---: | :---: | :---: |
| Unified Flatpak + Snap + APT + AppImage + Leftover | **Yes** | Partial | APT only | Flatpak only | Separate commands |
| Light (White) & Dark themes + Inspector pane | **Yes** | System theme | Basic | Libadwaita | Terminal only |
| Dedicated Cache Sweeper without uninstalling apps | **Yes** | No | No | No | Manual |
| Multi-selector checkboxes + Search-Select All | **Yes** | No | Multi-mark | Yes | No |
| Native `.deb` package + single `.sh` + Zenity fallback | **Yes** | System app | System app | Flatpak only | CLI only |
| Dry-Run simulation + Recoverable Trash + Audit Export | **Yes** | No | No | Trash only | Manual |
| 64-bit multi-GB async disk sizing + 5-thread discovery | **Yes** | Limited | Package only | Partial | Manual `du` |

---

## Documentation Index

- **[Installation & Packaging Guide](docs/INSTALLATION.md)** — `.deb` installation, local builds, `install.sh`, Flatpak manifest notes, and SHA-256 verification.
- **[Architecture Deep Dive](docs/ARCHITECTURE.md)** — Class diagrams, parallel 5-thread discovery, 4-worker sizer, Light/Dark theme CSS, and `pkexec` batching.
- **[Package Engines & Data Matching](docs/PACKAGE_ENGINES.md)** — Technical internals of all 5 discovery & removal engines.
- **[Usage, Themes & Power Features Guide](docs/USAGE.md)** — Complete walkthrough of views, themes, Cache Sweeper, Inspector, Tools, and Zenity mode.
- **[Safety & Security Model](docs/SAFETY.md)** — Threat model, `PROTECTED_REL_PATHS`, regex validation, and privilege boundaries.
- **[Changelog](CHANGELOG.md)** — Full version history.
- **[Contributing Guide](CONTRIBUTING.md)** — Local test setup and contribution checklist.
- **[Security Policy](SECURITY.md)** — Security guarantees and vulnerability reporting.
- **[Live Website](https://ahmedbakr78.github.io/linux-app-deleter/)** — Interactive GitHub Pages website with simulator and live diagrams.

---

## Troubleshooting & FAQ

**1. Can I install it like a normal Ubuntu/Zorin app without running `.sh` files manually?**
Yes. Download `linux-app-deleter_2.1.0_all.deb` from Releases and double-click it (or run `sudo apt install ./linux-app-deleter_2.1.0_all.deb`), or run `install.sh`. It installs **App & Data Deleter** with its official rounded logo directly into your system application menu.

**2. How do I switch between White (Light) Mode and Dark Mode?**
Click the **Light** or **Dark** button in the top-right HeaderBar (or pass `--light` / `--dark`). Your choice is saved automatically.

**3. How can I free space without deleting any apps?**
Switch to the **Caches** tab in the HeaderBar, select the apps with large caches, and click **Sweep Caches...**. Only cache directories are removed; apps and settings stay untouched.

**4. Why does it handle >2 GB and 10+ GB app sandboxes without crashing?**
Both `COL_APP_SIZE_VAL` and `COL_DATA_SIZE_VAL` in `Gtk.ListStore` use 64-bit integers (`GObject.TYPE_INT64`), avoiding the 2 GiB signed 32-bit `gint` overflow limit in PyGObject.

**5. Why am I only prompted once for my password when deleting multiple APT and Snap apps?**
All validated `snap remove` and `apt-get purge` commands are batched into a single temporary script executed once via `pkexec`. User home files are always deleted separately as your own UID.

**6. How can I preview everything safely before deleting?**
Click the **Dry Run** toggle in the HeaderBar or run `delete-app --dry-run`. Every command and file path is logged in simulation mode without modifying anything on disk.

---

## Contributing & License

Contributions, bug reports, and pull requests are welcome! See [CONTRIBUTING.md](CONTRIBUTING.md).

Released under the **GNU Affero General Public License v3.0 (AGPL-3.0)** — see [LICENSE](LICENSE).
