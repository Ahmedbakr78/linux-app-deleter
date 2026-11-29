#!/usr/bin/env bash
# Build a native .deb package for Linux App & Data Deleter (Ubuntu / Debian / Zorin OS).

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd -- "${SCRIPT_DIR}/.." && pwd)"
VERSION="${1:-2.0.0}"
PKG_NAME="linux-app-deleter"
ARCH="all"
OUT_DIR="${ROOT_DIR}/dist"
STAGE_DIR="$(mktemp -d)"

cleanup() {
    rm -rf "$STAGE_DIR"
}
trap cleanup EXIT

BUILD_ROOT="${STAGE_DIR}/${PKG_NAME}_${VERSION}_${ARCH}"
mkdir -p \
    "${BUILD_ROOT}/DEBIAN" \
    "${BUILD_ROOT}/usr/bin" \
    "${BUILD_ROOT}/usr/share/applications" \
    "${BUILD_ROOT}/usr/share/icons/hicolor/scalable/apps" \
    "${BUILD_ROOT}/usr/share/metainfo" \
    "${BUILD_ROOT}/usr/share/doc/${PKG_NAME}"

install -m 0755 "${ROOT_DIR}/delete-app.sh" "${BUILD_ROOT}/usr/bin/delete-app"
install -m 0644 "${ROOT_DIR}/data/io.github.ahmedbakr78.LinuxAppDeleter.desktop" \
    "${BUILD_ROOT}/usr/share/applications/io.github.ahmedbakr78.LinuxAppDeleter.desktop"
install -m 0644 "${ROOT_DIR}/data/icons/io.github.ahmedbakr78.LinuxAppDeleter.svg" \
    "${BUILD_ROOT}/usr/share/icons/hicolor/scalable/apps/io.github.ahmedbakr78.LinuxAppDeleter.svg"
install -m 0644 "${ROOT_DIR}/data/io.github.ahmedbakr78.LinuxAppDeleter.metainfo.xml" \
    "${BUILD_ROOT}/usr/share/metainfo/io.github.ahmedbakr78.LinuxAppDeleter.metainfo.xml"
install -m 0644 "${ROOT_DIR}/README.md" "${BUILD_ROOT}/usr/share/doc/${PKG_NAME}/README.md"
install -m 0644 "${ROOT_DIR}/LICENSE" "${BUILD_ROOT}/usr/share/doc/${PKG_NAME}/copyright"

INSTALLED_SIZE_KB="$(du -sk "${BUILD_ROOT}/usr" | cut -f1)"

cat > "${BUILD_ROOT}/DEBIAN/control" <<EOF
Package: ${PKG_NAME}
Version: ${VERSION}
Section: utils
Priority: optional
Architecture: ${ARCH}
Installed-Size: ${INSTALLED_SIZE_KB}
Depends: bash, python3, python3-gi, gir1.2-gtk-3.0, zenity
Recommends: pkexec, xdg-utils
Maintainer: Ahmedbakr78 <149273854+Ahmedbakr78@users.noreply.github.com>
Homepage: https://ahmedbakr78.github.io/linux-app-deleter/
Description: GUI uninstaller to remove Linux apps together with their user data
 Fast GTK 3 and Zenity desktop application that discovers Flatpak, Snap,
 APT, AppImage, and leftover application directories, calculates disk usage
 asynchronously, and safely deletes selected apps and user data after
 explicit confirmation.
EOF

mkdir -p "$OUT_DIR"
DEB_PATH="${OUT_DIR}/${PKG_NAME}_${VERSION}_${ARCH}.deb"
dpkg-deb --root-owner-group --build "$BUILD_ROOT" "$DEB_PATH" >/dev/null
echo "Built Debian package: ${DEB_PATH}"
