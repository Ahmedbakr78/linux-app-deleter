# Changelog

All notable changes to **Linux App & Data Deleter** are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [2.1.0] - 2026-11-29

### Changed
- Relicensed the repository, package metadata, and documentation under **GNU Affero General Public License v3.0 (AGPL-3.0)**.

### Added
- **Official Rounded Application Icon Suite**:
  - Generated antialiased 4x-supersampled squircle PNG icons (`512x512`, `256x256`, `128x128`, `64x64`, `48x48`) and `docs/assets/logo-rounded.png`.
  - Wired rounded PNG window & dialog icons directly into `delete-app.sh` (`resolve_app_logo_path()`), `FeaturesDialog`, `.deb` package (`packaging/build-deb.sh`), `install.sh`, Flatpak manifest, and website favicon/header/hero (`docs/index.html`).
- **Expanded Documentation & Website**:
  - Added [docs/INSTALLATION.md](docs/INSTALLATION.md) covering `.deb` builds, one-line web install, Flatpak manifest notes, and `SHA256SUMS.txt` verification.
  - Expanded [README.md](README.md) with 12 Mermaid architecture & flow diagrams, configuration schema, export format specifications, performance details, and extended FAQ.
  - Upgraded [docs/index.html](docs/index.html) with live Mermaid diagram rendering synchronized with Light and Dark themes, rounded logo branding, and full multi-tab simulator.

## [2.0.0] - 2026-11-29

### Added
- **White (Light) Mode & Dark Mode** with instant HeaderBar switcher, `--light`/`--dark` flags, and persisted `settings.json`.
- **Parallel 5-Thread Discovery & 4-Worker 64-bit (`GObject.TYPE_INT64`) Size Scanner**.
- **Cache Sweeper Mode (`Caches`)**, **Collapsible Details Inspector**, **Cleanup Tools (`CleanToolsDialog`)**, **In-App Features Hub (24 features)**, and **Audit Report Export** (`JSON`, `CSV`, `Markdown`).
- **Native `.deb` Packaging** and curl-pipeable `install.sh`.

### Changed
- Removed all emoji characters from the UI, headers, columns (`Select`), and docs in favor of native GTK symbolic icon buttons.

## [1.0.0] - 2026-11-28

### Added
- Initial release with Flatpak, Snap, APT, AppImage, and Leftover Data engines, checkbox multi-selector, Zenity checklist fallback, recoverable Trash option, `--dry-run`, and safety path guards.
