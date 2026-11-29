<p align="center">
  <img src="docs/assets/banner.svg" alt="Linux App &amp; Data Deleter Banner" width="100%">
</p>

<h1 align="center">Linux App &amp; Data Deleter</h1>

<p align="center">
  <strong>Ultra-fast, free, zero-dependency Linux GUI uninstaller (<code>.deb</code> + single-file <code>.sh</code>) — removes Flatpak, Snap, APT, and AppImage apps with all user data, configs, caches, launchers, and leftover folders, featuring Light &amp; Dark modes, Cache Sweeper, Details Inspector, 24 built-in features, and mandatory confirmation.</strong>
</p>

<p align="center">
  <a href="https://ahmedbakr78.github.io/linux-app-deleter/"><img src="https://img.shields.io/badge/Website-GitHub%20Pages-2563eb?style=for-the-badge&logo=githubpages&logoColor=white" alt="Website"></a>
  <a href="https://github.com/Ahmedbakr78/linux-app-deleter/releases"><img src="https://img.shields.io/github/v/release/Ahmedbakr78/linux-app-deleter?style=for-the-badge&color=16a34a" alt="Latest Release"></a>
  <a href="https://github.com/Ahmedbakr78/linux-app-deleter/actions/workflows/ci.yml"><img src="https://img.shields.io/github/actions/workflow/status/Ahmedbakr78/linux-app-deleter/ci.yml?branch=main&style=for-the-badge&label=CI" alt="CI Status"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-f59e0b?style=for-the-badge" alt="MIT License"></a>
  <img src="https://img.shields.io/badge/Themes-Light%20%26%20Dark-0ea5e9?style=for-the-badge" alt="Light and Dark Themes">
  <img src="https://img.shields.io/badge/Install-.deb%20%7C%20curl%20%7C%20.sh-ec4899?style=for-the-badge" alt="Install Options">
</p>

---

## Table of Contents

- [Overview](#overview)
- [Install Options (Best Format Choice Explained)](#install-options-best-format-choice-explained)
- [Complete 24-Feature List](#complete-24-feature-list)
- [System Architecture & Parallel Pipeline](#system-architecture--parallel-pipeline)
- [Multi-Source Discovery & Cache Correlation](#multi-source-discovery--cache-correlation)
- [Home Data Correlation & Collision Avoidance](#home-data-correlation--collision-avoidance)
- [Multi-Selector State Machine](#multi-selector-state-machine)
- [Interactive Confirmation & Safe Execution Sequence](#interactive-confirmation--safe-execution-sequence)
- [Privilege Boundary & Path Security](#privilege-boundary--path-security)
- [4-Worker Asynchronous Disk-Size Scanner](#4-worker-asynchronous-disk-size-scanner)
- [Trash vs. Permanent & Cache-Only Matrix](#trash-vs-permanent--cache-only-matrix)
- [CLI Options & Keyboard Shortcuts](#cli-options--keyboard-shortcuts)
- [Safety Guarantees & Protected Paths](#safety-guarantees--protected-paths)
- [Comparison with Other Linux Cleanup Tools](#comparison-with-other-linux-cleanup-tools)
- [Documentation Index](#documentation-index)
- [Troubleshooting & FAQ](#troubleshooting--faq)
- [Contributing & License](#contributing--license)

---

## Overview

**Linux App & Data Deleter** (`delete-app.sh` / `linux-app-deleter`) is a fast, native GTK 3 and Zenity 4 desktop utility designed for Ubuntu, Debian, Zorin OS, Linux Mint, and Pop!\_OS (Wayland and X11).

Uninstalling software on Linux through standard package commands routinely leaves gigabytes behind:
- Flatpak leaves `~/.var/app/<app-id>` (often multi-GB sandboxes) unless `--delete-data` is passed.
- Snap creates compressed snapshots unless `--purge` is passed.
- APT `remove` leaves `/etc` config files, unused dependencies, and **all** user files in `~/.config`, `~/.local/share`, `~/.cache`, and KDE `*rc` files.
- AppImages leave `.desktop` shortcuts, sidecar `.icons`, and `~/.config` / reverse-DNS directories like `~/.config/net.imput.helium`.

**Linux App & Data Deleter** brings all five ecosystems (**Flatpak**, **Snap**, **APT**, **AppImage/Local**, and **Leftover Data**) into one unified, zero-emoji native interface with **White (Light) Mode & Dark Mode**, an interactive **Details Inspector**, a **Cache Sweeper**, **Cleanup Tools**, an **In-App Features Hub**, and **mandatory confirmation** before anything is modified.

> Live interactive website: **[https://ahmedbakr78.github.io/linux-app-deleter/](https://ahmedbakr78.github.io/linux-app-deleter/)**

---

## Install Options (Best Format Choice Explained)

### Why Native `.deb` + `install.sh` Is Chosen Over Sandboxed Flatpak
Because an application uninstaller must directly inspect host `dpkg-query`, `apt-get`, `snap`, `flatpak`, `/proc`, `pkexec`, and `$HOME` data folders, a native **`.deb` package** (with AppStream metadata and scalable icon) plus a **one-line user installer (`install.sh`)** runs cleanly without Flatpak `bwrap` sandbox restrictions or a ~300 MB runtime download. A Flathub-compatible Flatpak manifest is also provided in [`packaging/flatpak/`](packaging/flatpak/io.github.ahmedbakr78.LinuxAppDeleter.yml).

### Option 1: Install Native `.deb` Package (Recommended for Ubuntu / Debian / Zorin OS)
Download `linux-app-deleter_2.0.0_all.deb` from **[GitHub Releases](https://github.com/Ahmedbakr78/linux-app-deleter/releases/latest)** and double-click it in your Software app, or install via terminal:

```bash
curl -LO https://github.com/Ahmedbakr78/linux-app-deleter/releases/download/v2.0.0/linux-app-deleter_2.0.0_all.deb
sudo apt install ./linux-app-deleter_2.0.0_all.deb
delete-app
```

### Option 2: One-Line User Install (No `sudo` Needed)
```bash
curl -fsSL https://raw.githubusercontent.com/Ahmedbakr78/linux-app-deleter/main/install.sh | bash
```
Installs `~/.local/bin/delete-app`, desktop launcher `~/.local/share/applications/io.github.ahmedbakr78.LinuxAppDeleter.desktop`, and scalable SVG icon. Uninstall anytime with `./install.sh --uninstall`.

### Option 3: Run Standalone Script Directly (Zero Install)
```bash
git clone https://github.com/Ahmedbakr78/linux-app-deleter.git
cd linux-app-deleter
chmod +x delete-app.sh
./delete-app.sh --dry-run
```

---

## Complete 24-Feature List

All 24 features are built into the app free with zero external `pip` dependencies and can also be browsed and launched directly inside the **Features** dialog in the HeaderBar:

| Category | Feature | Description |
| :--- | :--- | :--- |
| **Discovery** | 1. **Flatpak System & User Engine** | Lists system and user Flatpaks with `~/.var/app` sandboxes and host config checks. |
| **Discovery** | 2. **Snap Engine + Base Filter** | Separates desktop Snaps from runtime bases (`core*`, `gnome-*`, `mesa-*`) with exact `.snap` sizes. |
| **Discovery** | 3. **APT Desktop & Manual Packages** | Batched `dpkg -S` + `dpkg-query` discovery across desktop apps and manual CLI packages (`All APT`). |
| **Discovery** | 4. **AppImage & Portable Bundles** | Scans `~/AppImages`, `~/Applications`, `~/.local/bin`, `.desktop` launchers, and sidecar icons. |
| **Discovery** | 5. **Leftover / Orphan Data Scanner** | Finds uninstalled `~/.var/app/*`, `~/snap/*`, and broken local `.desktop` launchers. |
| **Cleaners** | 6. **Cache Sweeper Mode (`Caches`)** | Wipes only app cache folders (`~/.cache/*`, sandbox/snap caches) while keeping apps installed. |
| **Cleaners** | 7. **Unused Flatpak Runtimes** | Runs `flatpak uninstall --unused` preview and cleans orphaned runtimes/SDKs after confirmation. |
| **Cleaners** | 8. **APT Autoremove & Package Cache** | Purges orphaned APT dependencies and clears `/var/cache/apt/archives` via `pkexec`. |
| **Selection** | 9. **Checkbox Multi-Selector** | Check multiple apps across sources with `Select All` (`Ctrl+A`), `Space` toggle, and `Clear`. |
| **Selection** | 10. **App-Only vs. Data-Only Control** | Toggle individual app checkboxes and per-folder data checkboxes inside confirmation. |
| **Selection** | 11. **Hide System Packages Filter** | Filter out `[system]` core OS packages cleanly while keeping them available on demand. |
| **Safety** | 12. **Mandatory Confirmation Modal** | Always asks *"Do you want to delete ...?"* with **Cancel** focused by default. |
| **Safety** | 13. **Recoverable Trash Mode (`gio`)** | Move user data folders and AppImages to Trash instead of permanent deletion. |
| **Safety** | 14. **Live Dry-Run Toggle** | Toggle `--dry-run` in the HeaderBar anytime to simulate actions without disk writes. |
| **Safety** | 15. **Protected Home Path Guard** | Blocks `~`, `~/.config`, `~/.local/share`, `~/Documents`, `~/.ssh`, and never follows symlinks. |
| **Safety** | 16. **Running App Process Guard** | Detects active `/proc` processes for selected apps and offers clean `SIGTERM` stop first. |
| **Speed** | 17. **Parallel Multi-Engine Scan** | Runs Flatpak, Snap, APT, AppImage, and Home scans concurrently in 5 parallel threads. |
| **Speed** | 18. **4-Worker Async Disk Sizer** | Scans multi-GB sandboxes across 4 worker threads with batched UI updates. |
| **UI & Workflow** | 19. **White (Light) & Dark Themes** | Instant Light and Dark theme switcher persisted in `~/.config/linux-app-deleter/settings.json`. |
| **UI & Workflow** | 20. **Collapsible Details Inspector** | Inspect footprint breakdown, running PIDs, and open or wipe individual folders inline. |
| **UI & Workflow** | 21. **Quick Sort Presets** | Sort instantly by Name (A-Z), Largest Data, Largest App, Checked First, or Source. |
| **UI & Workflow** | 22. **Export Audit Report** | Save complete app and user-data disk inventory to **JSON**, **CSV**, or **Markdown**. |
| **UI & Workflow** | 23. **Reverse-DNS & KDE `*rc` Matching** | Detects `~/.config/net.imput.*` and `~/.config/*rc` files while guarding generic `StartupWMClass`. |
| **UI & Workflow** | 24. **Zenity Checklist Fallback** | Full `--zenity` checklist workflow for minimal desktops without PyGObject GTK 3. |

---

## System Architecture & Parallel Pipeline

```mermaid
flowchart TB
    Start["Launch delete-app.sh (--light, --dark, --all, --dry-run, --zenity)"] --> DisplayCheck{"DISPLAY or WAYLAND_DISPLAY set?"}
    DisplayCheck -- "No" --> ErrExit["Print display error and exit 1"]
    DisplayCheck -- "Yes" --> Backend{"--zenity == 0 and Gtk 3.0 available?"}

    Backend -- "No" --> ZenityUI["run_zenity_fallback (Zenity --checklist)"]
    Backend -- "Yes" --> GTKApp["AppDeleterWindow (GTK 3 Light / Dark Theme Engine)"]

    subgraph ParallelPool ["Parallel Discovery (5 Threads)"]
        T1["_fetch_flatpak_raw()"]
        T2["_fetch_snap_raw()"]
        T3["_fetch_apt_raw()"]
        T4["_fetch_local_raw()"]
        T5["scan_home_data_dirs()"]
    end

    GTKApp --> ParallelPool
    ParallelPool --> Correlate["attach_user_data_paths() + precompute search_blob"]
    Correlate --> Model["ListStore -> TreeModelFilter -> TreeModelSort"]
    Correlate --> Sizer["4-Worker ThreadPoolExecutor (_start_background_size_scan)"]
    Sizer -->|"Batched GLib.idle_add"| Model
    Model --> TreeView["TreeView + Collapsible Inspector + Stats Strip"]
    TreeView --> Confirm["ConfirmDeleteDialog (Per-Item Checkboxes)"]
    Confirm --> Executor["ProgressDialog + Privileged/User Worker"]
```

---

## Multi-Source Discovery & Cache Correlation

```mermaid
flowchart LR
    FP["Flatpak Engine"] --> FPCache["~/.var/app/<id> + /cache"]
    SN["Snap Engine"] --> SNCache["~/snap/<name> + /common/.cache"]
    APT["APT Engine (dpkg -S + dpkg-query)"] --> APTCache["~/.config, ~/.local/share, ~/.cache, *rc"]
    APP["AppImage & Local Engine"] --> APPCache["Executable/Bundle + .desktop + .icons + ~/.config"]
    LEFT["Leftover Data Engine"] --> Orphan["Uninstalled ~/.var/app, ~/snap & broken .desktop"]

    FPCache & SNCache & APTCache & APPCache --> Modes{"Active View Mode?"}
    Orphan --> Modes
    Modes -- "Apps" --> V1["Desktop Apps"]
    Modes -- "All APT" --> V2["Manual CLI & System Packages"]
    Modes -- "Caches" --> V3["Cache Sweeper (Apps with Cache Only)"]
    Modes -- "Leftovers" --> V4["Orphan Folders & Broken Launchers"]
```

---

## Home Data Correlation & Collision Avoidance

```mermaid
flowchart TD
    HomeDirs["scan_home_data_dirs()"] --> Exact["Index ~/.config, ~/.local/share, ~/.cache, ~/.local/state"]
    HomeDirs --> RDNS["Index reverse-DNS folder tails (net.imput.helium -> helium)"]
    HomeDirs --> RCFiles["Index KDE *rc config files (akregatorrc -> akregator)"]

    Meta["App Identifiers"] --> WMGuard{"StartupWMClass in GENERIC_WM_CLASSES?"}
    WMGuard -- "Yes (chromium-browser, electron)" --> SkipWM["Skip WMClass to protect ~/.config/chromium"]
    WMGuard -- "No" --> Tokens["_normalized_tokens()"]

    Tokens --> TypeCheck{"App Source?"}
    TypeCheck -- "Flatpak" --> FPPrimary["Pre-check ~/.var/app/<id>; leave host ~/.config unchecked"]
    TypeCheck -- "Snap" --> SNPrimary["Pre-check ~/snap/<name>; guard shared ~/.mozilla"]
    TypeCheck -- "APT / AppImage" --> NativePrimary["Pre-check exact matches & ~/.<token> (len >= 4)"]

    FPPrimary & SNPrimary & NativePrimary --> Guard{"is_safe_user_delete_path()?"}
    Guard -- "Protected or outside HOME" --> Block["Reject"]
    Guard -- "Safe" --> Attach["Attach DataPathItem & CachePathItem"]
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

## Privilege Boundary & Path Security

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

## 4-Worker Asynchronous Disk-Size Scanner

```mermaid
flowchart LR
    FastStart["5-Thread Parallel Discovery (~0.3s)"] --> Render["Populate Gtk.ListStore Immediately"]
    Render --> Pool["4-Worker ThreadPoolExecutor"]
    Pool --> Scan["compute_path_size() via os.scandir() (no symlink follow)"]
    Scan --> Batch["Batch every 12 items via GLib.idle_add(_apply_batch_size_updates)"]
    Batch --> LiveUI["Updates Data Size, Stats Strip, Inspector & Status Bar"]
```

---

## Trash vs. Permanent & Cache-Only Matrix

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

## CLI Options & Keyboard Shortcuts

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

### Keyboard Shortcuts

| Shortcut | Action |
| :--- | :--- |
| `Ctrl+F` | Focus the instant search bar |
| `Ctrl+A` | Select all visible non-system rows |
| `Space` | Toggle checkboxes on highlighted row(s) |
| `Delete` | Open confirmation dialog for checked/highlighted items |
| `F5` / `Ctrl+R` | Rescan all packages, caches, leftovers, and disk sizes |
| `Esc` | Clear the active search query |

---

## Safety Guarantees & Protected Paths

- **Protected Home Paths (`PROTECTED_REL_PATHS`)**: Never allows deleting `~`, `Desktop`, `Documents`, `Downloads`, `Music`, `Pictures`, `Videos`, `Public`, `Templates`, `.config`, `.local`, `.local/share`, `.local/state`, `.local/bin`, `.cache`, `.var`, `.var/app`, `snap`, `AppImages`, `Applications`, `.ssh`, `.gnupg`, `.pki`, `.local/share/keyrings`, `.local/share/applications`, `.local/share/Trash`, `.config/dconf`, `.config/gtk-3.0`, `.config/gtk-4.0`, `.config/pulse`, `.config/systemd`, or `.config/linux-app-deleter`.
- **Symlink Guard**: Never recurses through symlinked roots during sizing or deletion.
- **Generic WMClass Filter**: `GENERIC_WM_CLASSES` (`chromium-browser`, `electron`, etc.) prevents web-app launchers from claiming `~/.config/chromium`.
- **Critical OS Warnings**: System packages (`Essential`, `Priority: required|important`, `systemd`, `gnome-shell`, `zorin-os-*`, `linux-image-*`) are tagged `[system]`, skipped by **Select All**, and display a red warning inside confirmation.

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

---

## Documentation Index

- **[Architecture Deep Dive](docs/ARCHITECTURE.md)**
- **[Package Engines & Data Matching](docs/PACKAGE_ENGINES.md)**
- **[Usage, Themes & Power Features Guide](docs/USAGE.md)**
- **[Safety & Security Model](docs/SAFETY.md)**
- **[Changelog](CHANGELOG.md)**
- **[Contributing Guide](CONTRIBUTING.md)**
- **[Security Policy](SECURITY.md)**
- **[Live Website](https://ahmedbakr78.github.io/linux-app-deleter/)**

---

## Troubleshooting & FAQ

**1. Can I install it like a normal Ubuntu/Zorin app without running scripts from terminal every time?**
Yes. Download `linux-app-deleter_2.0.0_all.deb` from Releases and double-click it (or run `sudo apt install ./linux-app-deleter_2.0.0_all.deb`), or run the one-line user installer `install.sh`. It adds **App & Data Deleter** directly to your desktop menu with its icon.

**2. How do I switch between White (Light) Mode and Dark Mode?**
Click the **Light** or **Dark** button in the top-right HeaderBar (or pass `--light` / `--dark`). Your choice is saved automatically.

**3. How can I free space without deleting any apps?**
Switch to the **Caches** tab in the HeaderBar, check the apps with large caches, and click **Sweep Caches...**. Only cache folders are removed; your apps and settings stay intact.

---

## Contributing & License

Contributions, bug reports, and pull requests are welcome! See [CONTRIBUTING.md](CONTRIBUTING.md).

Released under the **MIT License** — see [LICENSE](LICENSE).
