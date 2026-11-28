# Changelog

All notable changes to **Linux App & Data Deleter** are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.0.0] - 2026-11-28

### Added
- **Single-file `.sh` GUI App & Data Deleter (`delete-app.sh`)**:
  - Primary **GTK 3** (`python3-gi`) interface with **Zenity 4 checklist fallback** (`--zenity`).
  - **5 discovery engines**:
    - **Flatpak** (`system` & `user`) with `~/.var/app/<id>` sandbox data discovery.
    - **Snap** (`snap list`) with `~/snap/<name>` data discovery and automatic hiding of base/runtime snaps (`core*`, `gnome-*`, `mesa-*`, `bare`, `snapd`).
    - **APT / `.deb`** desktop app discovery via fast batched `dpkg -S` + `dpkg-query`, plus **All APT** mode (`--all`) for manually installed CLI/system packages.
    - **AppImage & Local Portable Apps** across `~/AppImages`, `~/Applications`, `~/.local/bin`, and `~/.local/share/applications/*.desktop` (detecting executables, dedicated app bundle folders, `.desktop` launchers, and Gear Lever sidecar icons).
    - **Leftover Data** tab detecting orphaned `~/.var/app/*`, `~/snap/*`, and broken local `.desktop` launchers whose target executables no longer exist.
  - **Smart Home Data Correlation Engine**:
    - Exact matching across `~/.config`, `~/.local/share`, `~/.cache`, `~/.local/state`, and dot-directories (`~/.<app>`).
    - Reverse-DNS config directory matching (e.g. `~/.config/net.imput.helium`) and KDE `*rc` config file matching (e.g. `~/.config/akregatorrc`).
    - Native-vs-Flatpak collision guard and `GENERIC_WM_CLASSES` filter so Chromium/Electron PWAs never claim `~/.config/chromium`.
    - Asynchronous background disk-size scanner (`os.scandir` without blocking GTK).
  - **Multi-Selector**:
    - Clickable `✓` checkbox column (`Gtk.CellRendererToggle`), `Select All` (skipping `[system]` packages), `Clear`, `Space` toggle, `Ctrl+A`, dynamic `Delete Selected (N)...` label, and Zenity `--checklist`.
  - **Interactive Confirmation Dialog (`ConfirmDeleteDialog`)**:
    - Mandatory `"Do you want to delete ... and its data?"` modal prompt with **Cancel** focused by default.
    - Individual checkboxes per app and per data folder with live **Estimated space to free** calculation, **Select All Data** / **App Only (No Data)** buttons, optional **Move to Trash** (`gio trash`), optional **APT autoremove --purge**, and running-process `SIGTERM` prompt.
  - **Safe Execution & Dry-Run Mode (`--dry-run`)**:
    - Batches privileged Snap/APT operations into a single `pkexec` prompt with strict package identifier regex validation.
    - Executes all home-directory deletions strictly as the unprivileged current user, guarded by `is_safe_user_delete_path()` and `PROTECTED_REL_PATHS`.
- **Supporting Repository Infrastructure**:
  - User-local installer (`install.sh` with `--install` / `--uninstall`).
  - Comprehensive documentation (`README.md`, `docs/ARCHITECTURE.md`, `docs/SAFETY.md`, `docs/USAGE.md`, `docs/PACKAGE_ENGINES.md`).
  - Custom SVG banner (`docs/assets/banner.svg`) and interactive GitHub Pages website (`docs/index.html`).
  - Automated test suite (`tests/test_delete_app.py`) and GitHub Actions CI workflow (`.github/workflows/ci.yml`).
