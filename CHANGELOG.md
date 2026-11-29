# Changelog

All notable changes to **Linux App & Data Deleter** are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [2.0.0] - 2026-11-29

### Added
- **White (Light) Mode & Dark Mode**:
  - Instant HeaderBar **Light / Dark** theme switcher (`--light` / `--dark` CLI flags) with custom GTK 3 CSS styling, adaptive row Pango markup contrast, and persistent user settings in `~/.config/linux-app-deleter/settings.json`.
- **Parallel Discovery & 4-Worker Disk-Size Scanner**:
  - Runs Flatpak, Snap, APT, AppImage/Local, and home directory indexing concurrently via `ThreadPoolExecutor`.
  - Scans multi-gigabyte data and cache directories across 4 worker threads with batched `GLib.idle_add` UI updates and precomputed `search_blob` filtering.
- **Cache Sweeper Mode (`Caches`)**:
  - Dedicated view and **Sweep Cache...** action to clean `~/.cache/*`, `~/.var/app/<id>/cache`, and `~/snap/<pkg>/common/.cache` without uninstalling applications.
- **Collapsible Details Inspector Side Panel**:
  - Displays app footprint breakdown, active running process count + **Stop App** button, per-path **Open** folder buttons, and quick **Wipe Data Only** / **Sweep Cache** triggers.
- **Power Cleanup Tools & In-App Features Hub**:
  - **Features** catalog dialog listing all 24 built-in capabilities with live search and direct action buttons.
  - **Tools** dialog for **Unused Flatpak Runtimes** (`flatpak uninstall --unused`), **APT Autoremove & Package Cache Clean**, and **Audit Report Export** (`JSON`, `CSV`, `Markdown`).
  - Live **Dry Run** toggle button in the HeaderBar, **Hide System** filter toggle, **Sort Presets** dropdown, and live **Stats Dashboard Strip**.
- **Native Install & Distribution Packaging**:
  - Reproducible `.deb` package builder (`packaging/build-deb.sh`), scalable SVG app icon, validated `.desktop` and AppStream `.metainfo.xml`, Flathub manifest (`packaging/flatpak/`), and curl-pipeable `install.sh`.

### Changed
- Removed all emoji characters from the UI, headers, columns (`Select`), and documentation in favor of native GTK symbolic icon buttons.

## [1.0.0] - 2026-11-28

### Added
- Initial release with 5 discovery engines (Flatpak, Snap, APT, AppImage/Local, Leftover Data), checkbox multi-selector, Zenity checklist fallback, recoverable Trash option, `--dry-run`, and safety path guards.
