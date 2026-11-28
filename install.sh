#!/usr/bin/env bash
# User-local installer for Linux App & Data Deleter (no root required to install).

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
SRC_SCRIPT="${SCRIPT_DIR}/delete-app.sh"

BIN_DIR="${HOME}/.local/bin"
APP_DIR="${HOME}/.local/share/applications"
BIN_PATH="${BIN_DIR}/delete-app"
DESKTOP_PATH="${APP_DIR}/app-deleter.desktop"

usage() {
    cat <<'EOF'
Usage: install.sh [OPTIONS]

Install or uninstall Linux App & Data Deleter for the current user.

Options:
  --install     Install to ~/.local/bin/delete-app and add a desktop menu entry (default)
  --uninstall   Remove installed binary and desktop menu entry
  -h, --help    Show this help message and exit
EOF
}

ACTION="install"
for arg in "$@"; do
    case "$arg" in
        --install)
            ACTION="install"
            ;;
        --uninstall)
            ACTION="uninstall"
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            echo "Unknown option: $arg" >&2
            usage >&2
            exit 2
            ;;
    esac
done

if [[ "$ACTION" == "uninstall" ]]; then
    rm -f "$BIN_PATH" "$DESKTOP_PATH"
    if command -v update-desktop-database >/dev/null 2>&1; then
        update-desktop-database "$APP_DIR" >/dev/null 2>&1 || true
    fi
    echo "Uninstalled Linux App & Data Deleter from ${BIN_PATH} and ${DESKTOP_PATH}."
    exit 0
fi

if [[ ! -f "$SRC_SCRIPT" ]]; then
    echo "Error: Could not find ${SRC_SCRIPT}" >&2
    exit 1
fi

mkdir -p "$BIN_DIR" "$APP_DIR"
install -m 0755 "$SRC_SCRIPT" "$BIN_PATH"

cat > "$DESKTOP_PATH" <<EOF
[Desktop Entry]
Version=1.0
Type=Application
Name=App & Data Deleter
GenericName=GUI Application & Data Uninstaller
Comment=Uninstall Flatpak, Snap, APT, and AppImage apps along with their user data after confirmation
Exec=${BIN_PATH}
Icon=user-trash-full
Terminal=false
Categories=System;Settings;Utility;
Keywords=uninstall;delete;remove;app;data;flatpak;snap;apt;appimage;cleanup;
StartupNotify=true
EOF

chmod 0644 "$DESKTOP_PATH"
if command -v update-desktop-database >/dev/null 2>&1; then
    update-desktop-database "$APP_DIR" >/dev/null 2>&1 || true
fi

echo "Installed executable: ${BIN_PATH}"
echo "Installed menu entry: ${DESKTOP_PATH}"
if [[ ":${PATH}:" != *":${BIN_DIR}:"* ]]; then
    echo "Note: Add ${BIN_DIR} to your PATH to run 'delete-app' directly from any terminal."
fi
