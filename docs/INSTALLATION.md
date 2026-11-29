# Installation, Packaging & Verification Guide

**Linux App & Data Deleter** can be installed system-wide via a native `.deb` package, user-locally via `install.sh` (local or `curl`), or run directly as a portable `.sh` script without installation.

---

## Package Format Decision

```mermaid
flowchart TD
    Goal["Uninstall Host Apps: Flatpak + Snap + APT + AppImage + $HOME Data"] --> Choice{"Choose Distribution Format"}
    Choice -- "Native .deb Package (Recommended)" --> DebPros["Direct host access to dpkg, apt-get, snap, flatpak, pkexec & $HOME; ~42 KB size; GNOME/Zorin Software Center ready"]
    Choice -- "User Installer (install.sh)" --> UserPros["Zero sudo required; installs ~/.local/bin/delete-app + 5 rounded hicolor PNG icon sizes + .desktop launcher"]
    Choice -- "Standalone Script (delete-app.sh)" --> PortablePros["Zero install; run directly from any directory with --dry-run or --zenity"]
    Choice -- "Sandboxed Flatpak Manifest" --> FlatpakNote["Provided in packaging/flatpak/ for reference; requires broad host permissions to manage host apt/snap"]
```

---

## Method 1: Native `.deb` Package (Recommended)

### Install from GitHub Releases
```bash
curl -LO https://github.com/Ahmedbakr78/linux-app-deleter/releases/download/v2.1.0/linux-app-deleter_2.1.0_all.deb
sudo apt update
sudo apt install ./linux-app-deleter_2.1.0_all.deb
```

### Build the `.deb` Locally from Source
```bash
git clone https://github.com/Ahmedbakr78/linux-app-deleter.git
cd linux-app-deleter
./packaging/build-deb.sh 2.1.0
sudo apt install ./dist/linux-app-deleter_2.1.0_all.deb
```

### Installed Paths Inside the `.deb`
| Path | Purpose |
| :--- | :--- |
| `/usr/bin/delete-app` | Main executable (`delete-app.sh`) |
| `/usr/share/applications/io.github.ahmedbakr78.LinuxAppDeleter.desktop` | Desktop menu entry |
| `/usr/share/icons/hicolor/{48x48,64x64,128x128,256x256,512x512}/apps/io.github.ahmedbakr78.LinuxAppDeleter.png` | Official rounded PNG icons |
| `/usr/share/metainfo/io.github.ahmedbakr78.LinuxAppDeleter.metainfo.xml` | AppStream metadata for Software Centers |
| `/usr/share/doc/linux-app-deleter/{README.md,copyright}` | Documentation & AGPL-3.0 copyright |

### Remove the `.deb` Package
```bash
sudo apt purge linux-app-deleter
```

---

## Method 2: One-Line User Install (`install.sh`, No `sudo`)

### Remote Web Install
```bash
curl -fsSL https://raw.githubusercontent.com/Ahmedbakr78/linux-app-deleter/main/install.sh | bash
```

### Local Repo Install
```bash
./install.sh
```

Installs:
- `~/.local/bin/delete-app`
- `~/.local/share/applications/io.github.ahmedbakr78.LinuxAppDeleter.desktop`
- `~/.local/share/icons/hicolor/{48x48,64x64,128x128,256x256,512x512}/apps/io.github.ahmedbakr78.LinuxAppDeleter.png`

To uninstall user-local files:
```bash
./install.sh --uninstall
```

---

## Method 3: Verify Release Checksums

Every release ships `SHA256SUMS.txt`:
```bash
curl -LO https://github.com/Ahmedbakr78/linux-app-deleter/releases/download/v2.1.0/SHA256SUMS.txt
sha256sum -c --ignore-missing SHA256SUMS.txt
```
