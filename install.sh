#!/usr/bin/env bash
# User-local or remote installer for Linux App & Data Deleter.
# Works locally (./install.sh) or piped from curl:
#   curl -fsSL https://raw.githubusercontent.com/Ahmedbakr78/linux-app-deleter/main/install.sh | bash

set -euo pipefail

REPO_RAW="https://raw.githubusercontent.com/Ahmedbakr78/linux-app-deleter/main"
APP_ID="io.github.ahmedbakr78.LinuxAppDeleter"

SCRIPT_SOURCE="${BASH_SOURCE[0]:-}"
SCRIPT_DIR=""
if [[ -n "$SCRIPT_SOURCE" && -f "$SCRIPT_SOURCE" ]]; then
    SCRIPT_DIR="$(cd -- "$(dirname -- "$SCRIPT_SOURCE")" && pwd)"
fi

BIN_DIR="${HOME}/.local/bin"
APP_DIR="${HOME}/.local/share/applications"
ICON_DIR="${HOME}/.local/share/icons/hicolor/scalable/apps"
BIN_PATH="${BIN_DIR}/delete-app"
DESKTOP_PATH="${APP_DIR}/${APP_ID}.desktop"
LEGACY_DESKTOP_PATH="${APP_DIR}/app-deleter.desktop"
ICON_PATH="${ICON_DIR}/${APP_ID}.svg"

usage() {
    cat <<'EOF'
Usage: install.sh [OPTIONS]

Install or uninstall Linux App & Data Deleter for the current user.

Options:
  --install     Install to ~/.local/bin/delete-app with desktop icon & launcher (default)
  --uninstall   Remove installed binary, icon, and desktop menu entry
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
    rm -f "$BIN_PATH" "$DESKTOP_PATH" "$LEGACY_DESKTOP_PATH" "$ICON_PATH"
    if command -v update-desktop-database >/dev/null 2>&1; then
        update-desktop-database "$APP_DIR" >/dev/null 2>&1 || true
    fi
    if command -v gtk-update-icon-cache >/dev/null 2>&1; then
        gtk-update-icon-cache -f -t "${HOME}/.local/share/icons/hicolor" >/dev/null 2>&1 || true
    fi
    echo "Uninstalled Linux App & Data Deleter from ${BIN_PATH} and ${DESKTOP_PATH}."
    exit 0
fi

TMP_DL=""
cleanup() {
    if [[ -n "$TMP_DL" && -d "$TMP_DL" ]]; then
        rm -rf "$TMP_DL"
    fi
}
trap cleanup EXIT

SRC_SCRIPT="${SCRIPT_DIR:+${SCRIPT_DIR}/delete-app.sh}"
SRC_ICON="${SCRIPT_DIR:+${SCRIPT_DIR}/data/icons/${APP_ID}.svg}"

if [[ -z "$SRC_SCRIPT" || ! -f "$SRC_SCRIPT" ]]; then
    TMP_DL="$(mktemp -d)"
    SRC_SCRIPT="${TMP_DL}/delete-app.sh"
    SRC_ICON="${TMP_DL}/${APP_ID}.svg"
    echo "Downloading Linux App & Data Deleter from GitHub..."
    if command -v curl >/dev/null 2>&1; then
        curl -fsSL "${REPO_RAW}/delete-app.sh" -o "$SRC_SCRIPT"
        curl -fsSL "${REPO_RAW}/data/icons/${APP_ID}.svg" -o "$SRC_ICON" || true
    elif command -v wget >/dev/null 2>&1; then
        wget -qO "$SRC_SCRIPT" "${REPO_RAW}/delete-app.sh"
        wget -qO "$SRC_ICON" "${REPO_RAW}/data/icons/${APP_ID}.svg" || true
    else
        echo "Error: Neither local files nor curl/wget were found." >&2
        exit 1
    fi
fi

mkdir -p "$BIN_DIR" "$APP_DIR" "$ICON_DIR"
install -m 0755 "$SRC_SCRIPT" "$BIN_PATH"

ICON_REF="user-trash-full"
if [[ -n "$SRC_ICON" && -f "$SRC_ICON" ]]; then
    install -m 0644 "$SRC_ICON" "$ICON_PATH"
    ICON_REF="$ICON_PATH"
fi

rm -f "$LEGACY_DESKTOP_PATH"
cat > "$DESKTOP_PATH" <<EOF
[Desktop Entry]
Version=1.0
Type=Application
Name=App & Data Deleter
GenericName=Application & Data Uninstaller
Comment=Uninstall Flatpak, Snap, APT, and AppImage apps along with their user data after confirmation
Exec=${BIN_PATH}
Icon=${ICON_REF}
Terminal=false
Categories=System;PackageManager;
Keywords=uninstall;delete;remove;app;data;flatpak;snap;apt;appimage;cleanup;cache;
StartupNotify=true
StartupWMClass=delete-app
EOF

chmod 0644 "$DESKTOP_PATH"
if command -v update-desktop-database >/dev/null 2>&1; then
    update-desktop-database "$APP_DIR" >/dev/null 2>&1 || true
fi
if command -v gtk-update-icon-cache >/dev/null 2>&1; then
    gtk-update-icon-cache -f -t "${HOME}/.local/share/icons/hicolor" >/dev/null 2>&1 || true
fi

echo "Installed executable: ${BIN_PATH}"
echo "Installed icon:       ${ICON_PATH}"
echo "Installed menu entry: ${DESKTOP_PATH}"
if [[ ":${PATH}:" != *":${BIN_DIR}:"* ]]; then
    echo "Note: Add ${BIN_DIR} to your PATH to run 'delete-app' directly from any terminal."
fi
