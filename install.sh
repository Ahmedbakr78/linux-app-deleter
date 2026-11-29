#!/usr/bin/env bash
# User-local or remote installer for Linux App & Data Deleter.
# Works locally (./install.sh) or piped from curl:
#   curl -fsSL https://raw.githubusercontent.com/Ahmedbakr78/linux-app-deleter/main/install.sh | bash

set -euo pipefail

REPO_RAW="https://raw.githubusercontent.com/Ahmedbakr78/linux-app-deleter/main"
APP_ID="io.github.ahmedbakr78.LinuxAppDeleter"
ICON_SIZES=(512 256 128 64 48)

SCRIPT_SOURCE="${BASH_SOURCE[0]:-}"
SCRIPT_DIR=""
if [[ -n "$SCRIPT_SOURCE" && -f "$SCRIPT_SOURCE" ]]; then
    SCRIPT_DIR="$(cd -- "$(dirname -- "$SCRIPT_SOURCE")" && pwd)"
fi

BIN_DIR="${HOME}/.local/bin"
APP_DIR="${HOME}/.local/share/applications"
ICON_THEME_BASE="${HOME}/.local/share/icons/hicolor"
BIN_PATH="${BIN_DIR}/delete-app"
DESKTOP_PATH="${APP_DIR}/${APP_ID}.desktop"
LEGACY_DESKTOP_PATH="${APP_DIR}/app-deleter.desktop"

usage() {
    cat <<'EOF'
Usage: install.sh [OPTIONS]

Install or uninstall Linux App & Data Deleter for the current user.

Options:
  --install     Install to ~/.local/bin/delete-app with rounded icons & desktop entry (default)
  --uninstall   Remove installed binary, icons, and desktop menu entry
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
    rm -f "$BIN_PATH" "$DESKTOP_PATH" "$LEGACY_DESKTOP_PATH" "${ICON_THEME_BASE}/scalable/apps/${APP_ID}.svg"
    for sz in "${ICON_SIZES[@]}"; do
        rm -f "${ICON_THEME_BASE}/${sz}x${sz}/apps/${APP_ID}.png"
    done
    if command -v update-desktop-database >/dev/null 2>&1; then
        update-desktop-database "$APP_DIR" >/dev/null 2>&1 || true
    fi
    if command -v gtk-update-icon-cache >/dev/null 2>&1; then
        gtk-update-icon-cache -f -t "$ICON_THEME_BASE" >/dev/null 2>&1 || true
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

download_file() {
    local url="$1"
    local dest="$2"
    if command -v curl >/dev/null 2>&1; then
        curl -fsSL "$url" -o "$dest"
    elif command -v wget >/dev/null 2>&1; then
        wget -qO "$dest" "$url"
    else
        return 1
    fi
}

SRC_SCRIPT="${SCRIPT_DIR:+${SCRIPT_DIR}/delete-app.sh}"
LOCAL_MODE=1
if [[ -z "$SRC_SCRIPT" || ! -f "$SRC_SCRIPT" ]]; then
    LOCAL_MODE=0
    TMP_DL="$(mktemp -d)"
    SRC_SCRIPT="${TMP_DL}/delete-app.sh"
    echo "Downloading Linux App & Data Deleter from GitHub..."
    if ! download_file "${REPO_RAW}/delete-app.sh" "$SRC_SCRIPT"; then
        echo "Error: Could not download delete-app.sh (curl or wget required)." >&2
        exit 1
    fi
fi

mkdir -p "$BIN_DIR" "$APP_DIR"
install -m 0755 "$SRC_SCRIPT" "$BIN_PATH"

INSTALLED_ICONS=0
for sz in "${ICON_SIZES[@]}"; do
    dest_dir="${ICON_THEME_BASE}/${sz}x${sz}/apps"
    dest_icon="${dest_dir}/${APP_ID}.png"
    mkdir -p "$dest_dir"
    if [[ "$LOCAL_MODE" -eq 1 && -f "${SCRIPT_DIR}/data/icons/${sz}x${sz}/apps/${APP_ID}.png" ]]; then
        install -m 0644 "${SCRIPT_DIR}/data/icons/${sz}x${sz}/apps/${APP_ID}.png" "$dest_icon"
        INSTALLED_ICONS=$((INSTALLED_ICONS + 1))
    elif [[ "$LOCAL_MODE" -eq 0 ]]; then
        if download_file "${REPO_RAW}/data/icons/${sz}x${sz}/apps/${APP_ID}.png" "$dest_icon" 2>/dev/null; then
            chmod 0644 "$dest_icon"
            INSTALLED_ICONS=$((INSTALLED_ICONS + 1))
        fi
    fi
done

ICON_REF="user-trash-full"
if [[ "$INSTALLED_ICONS" -gt 0 ]]; then
    ICON_REF="$APP_ID"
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
    gtk-update-icon-cache -f -t "$ICON_THEME_BASE" >/dev/null 2>&1 || true
fi

echo "Installed executable: ${BIN_PATH}"
echo "Installed icons:      ${INSTALLED_ICONS} rounded PNG size(s) under ${ICON_THEME_BASE}"
echo "Installed menu entry: ${DESKTOP_PATH}"
if [[ ":${PATH}:" != *":${BIN_DIR}:"* ]]; then
    echo "Note: Add ${BIN_DIR} to your PATH to run 'delete-app' directly from any terminal."
fi
