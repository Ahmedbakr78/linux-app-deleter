#!/usr/bin/env bash
# GUI App & Data Deleter for Linux desktops (Zorin OS / Ubuntu / GNOME GTK3 with Zenity fallback).
# Discovers installed apps (Flatpak, Snap, APT, AppImage/Local), user data/config/cache,
# and leftover app data, and ALWAYS asks for explicit confirmation before deleting anything.

set -u

usage() {
    cat <<'EOF'
Usage: delete-app.sh [OPTIONS]

Launch a fast GUI to inspect, multi-select, and delete applications along with
their user data, configuration, cache, and leftover directories.
Always asks for confirmation before making changes.

Options:
  --all       Start in "All APT" view instead of "Apps" view
  --light     Start in Light (White) theme
  --dark      Start in Dark theme
  --zenity    Use the lightweight Zenity checklist dialog instead of GTK3
  --dry-run   Simulate deletion and show what would be removed without changing anything
  -h, --help  Show this help message and exit
EOF
}

START_ALL=0
FORCE_ZENITY=0
DRY_RUN=0
THEME_OVERRIDE=""

for arg in "$@"; do
    case "$arg" in
        --all)
            START_ALL=1
            ;;
        --light)
            THEME_OVERRIDE="light"
            ;;
        --dark)
            THEME_OVERRIDE="dark"
            ;;
        --zenity)
            FORCE_ZENITY=1
            ;;
        --dry-run)
            DRY_RUN=1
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

if [[ -z "${DISPLAY:-}" && -z "${WAYLAND_DISPLAY:-}" ]]; then
    echo "Error: No graphical display detected (DISPLAY and WAYLAND_DISPLAY are unset)." >&2
    exit 1
fi

run_zenity_fallback() {
    if ! command -v zenity >/dev/null 2>&1; then
        echo "Error: Neither Python GTK3 (python3-gi) nor zenity is available." >&2
        exit 1
    fi

    local dry_banner=""
    if [[ "$DRY_RUN" -eq 1 ]]; then
        dry_banner="[DRY RUN - nothing will be deleted]\n"
    fi

    while true; do
        local rows=()

        # 1. Flatpak apps
        if command -v flatpak >/dev/null 2>&1; then
            while IFS=$'\t' read -r name app_id inst size; do
                [[ -z "$app_id" ]] && continue
                local dpath="$HOME/.var/app/$app_id"
                local dnote="None"
                if [[ -d "$dpath" ]]; then
                    dnote="${dpath/#$HOME/\~}"
                fi
                rows+=("FALSE" "flatpak::${inst}::${app_id}" "$name" "Flatpak (${inst})" "${size:-?}" "$dnote")
            done < <(flatpak list --app --columns=name,application,installation,size 2>/dev/null)
        fi

        # 2. Snap apps (skip runtime/base snaps)
        if command -v snap >/dev/null 2>&1; then
            while read -r sname sver _srev _strack _spub snotes; do
                [[ -z "$sname" || "$sname" == "Name" ]] && continue
                case "$snotes" in
                    base|snapd) continue ;;
                esac
                case "$sname" in
                    bare|snapd|core|core[0-9]*|gnome-*|gtk-common-themes|mesa-*|kf[0-9]-*|kde-frameworks-*|wine-platform*)
                        continue ;;
                esac
                local dpath="$HOME/snap/$sname"
                local dnote="None"
                if [[ -d "$dpath" ]]; then
                    dnote="${dpath/#$HOME/\~}"
                fi
                rows+=("FALSE" "snap::system::${sname}" "$sname" "Snap" "v${sver}" "$dnote")
            done < <(snap list --color=never 2>/dev/null)
        fi

        # 3. AppImages
        local appimage_dirs=("$HOME/AppImages" "$HOME/Applications" "$HOME/.local/bin")
        for adir in "${appimage_dirs[@]}"; do
            [[ -d "$adir" ]] || continue
            while IFS= read -r -d '' img; do
                local base
                base=$(basename "$img")
                rows+=("FALSE" "appimage::user::${img}" "$base" "AppImage" "$(du -sh "$img" 2>/dev/null | cut -f1)" "${img/#$HOME/\~}")
            done < <(find "$adir" -maxdepth 2 -type f \( -iname "*.AppImage" -o -iname "*.appimage" \) -print0 2>/dev/null)
        done

        # 4. APT Desktop apps (quick dpkg -S scan)
        if command -v dpkg >/dev/null 2>&1 && [[ -d /usr/share/applications ]]; then
            local -A seen_pkgs=()
            while IFS= read -r line; do
                [[ "$line" == *": "* ]] || continue
                local pkg_part="${line%%: *}"
                local desktop_file="${line#*: }"
                local pkg="${pkg_part%%,*}"
                pkg="${pkg%%:*}"
                [[ -z "$pkg" || -n "${seen_pkgs[$pkg]:-}" ]] && continue
                seen_pkgs["$pkg"]=1
                local dname=""
                dname=$(grep -m1 '^Name=' "$desktop_file" 2>/dev/null | cut -d= -f2-)
                [[ -z "$dname" ]] && dname="$pkg"
                local dnote=""
                for root in "$HOME/.config" "$HOME/.local/share" "$HOME/.cache"; do
                    if [[ -d "$root/$pkg" ]]; then
                        dnote="${dnote:+${dnote}, }${root/#$HOME/\~}/$pkg"
                    fi
                done
                [[ -z "$dnote" ]] && dnote="/etc (apt purge)"
                rows+=("FALSE" "apt::system::${pkg}" "$dname ($pkg)" "APT" "-" "$dnote")
            done < <(dpkg -S /usr/share/applications/*.desktop 2>/dev/null)
        fi

        if [[ ${#rows[@]} -eq 0 ]]; then
            zenity --info --title="App Deleter" --text="No removable applications found."
            exit 0
        fi

        local selection
        selection=$(
            zenity --list \
                --checklist \
                --title="App & Data Deleter" \
                --text="${dry_banner}Check one or more apps to delete with their data:" \
                --column="Select" \
                --column="Key" \
                --column="Application" \
                --column="Source" \
                --column="App Size" \
                --column="Detected Data" \
                --hide-column=2 \
                --print-column=2 \
                --separator="|" \
                --extra-button="Refresh" \
                --ok-label="Delete Selected..." \
                --cancel-label="Close" \
                --width=940 \
                --height=580 \
                "${rows[@]}" 2>/dev/null
        )
        local rc=$?

        if [[ "$selection" == "Refresh" ]]; then
            continue
        fi
        if [[ $rc -ne 0 || -z "$selection" ]]; then
            exit 0
        fi

        IFS='|' read -r -a keys <<< "$selection"
        local summary=""
        local -a flatpak_targets=()
        local -a root_cmds=()
        local -a app_paths=()
        local -a user_paths=()

        for key in "${keys[@]}"; do
            local kind="${key%%::*}"
            local rest="${key#*::}"
            local inst="${rest%%::*}"
            local target="${rest#*::}"
            case "$kind" in
                flatpak)
                    summary="${summary}  - Flatpak: ${target} (${inst})\n"
                    flatpak_targets+=("${inst}::${target}")
                    if [[ -d "$HOME/.var/app/$target" ]]; then
                        user_paths+=("$HOME/.var/app/$target")
                    fi
                    ;;
                snap)
                    summary="${summary}  - Snap: ${target}\n"
                    root_cmds+=("snap:${target}")
                    if [[ -d "$HOME/snap/$target" ]]; then
                        user_paths+=("$HOME/snap/$target")
                    fi
                    ;;
                appimage)
                    summary="${summary}  - AppImage: ${target/#$HOME/\~}\n"
                    app_paths+=("$target")
                    if [[ -d "$HOME/.local/share/applications" ]]; then
                        while IFS= read -r dfile; do
                            [[ -n "$dfile" ]] && app_paths+=("$dfile")
                        done < <(grep -lF -- "$target" "$HOME/.local/share/applications"/*.desktop 2>/dev/null || true)
                    fi
                    ;;
                apt)
                    summary="${summary}  - APT package: ${target}\n"
                    root_cmds+=("apt:${target}")
                    for root in "$HOME/.config" "$HOME/.local/share" "$HOME/.cache"; do
                        if [[ -d "$root/$target" ]]; then
                            user_paths+=("$root/$target")
                        fi
                    done
                    ;;
            esac
        done

        if [[ ${#user_paths[@]} -gt 0 ]]; then
            summary="${summary}\nUser data / files to delete:\n"
            for p in "${user_paths[@]}"; do
                summary="${summary}  - ${p/#$HOME/\~}\n"
            done
        fi

        local answer=""
        answer=$(
            zenity --question \
                --no-markup \
                --default-cancel \
                --title="Confirm Delete" \
                --text="${dry_banner}Do you want to delete the selected app(s) and their data?\n\n${summary}" \
                --ok-label="Delete App + Data" \
                --extra-button="Uninstall App Only (Keep Data)" \
                --cancel-label="Cancel" \
                --width=520 2>/dev/null
        )
        local q_rc=$?

        local delete_data=0
        if [[ $q_rc -eq 0 ]]; then
            delete_data=1
        elif [[ "$answer" == "Uninstall App Only (Keep Data)" ]]; then
            delete_data=0
        else
            continue
        fi

        if [[ "$DRY_RUN" -eq 1 ]]; then
            zenity --info --no-markup --title="Dry Run Result" \
                --text="Dry run enabled - no changes were made.\n\nWould delete:\n${summary}\nDelete user data: $( [[ $delete_data -eq 1 ]] && echo Yes || echo No )"
            continue
        fi

        local errors=""
        local item=""
        for item in "${flatpak_targets[@]}"; do
            local fp_inst="${item%%::*}"
            local fp_id="${item#*::}"
            local -a fp_args=("flatpak" "uninstall" "-y" "--noninteractive" "--${fp_inst}")
            if [[ $delete_data -eq 1 ]]; then
                fp_args+=("--delete-data")
            fi
            fp_args+=("$fp_id")
            if ! out=$("${fp_args[@]}" 2>&1); then
                errors="${errors}${fp_id}: ${out}\n"
            fi
        done

        if [[ ${#root_cmds[@]} -gt 0 ]]; then
            local joined="export DEBIAN_FRONTEND=noninteractive; "
            local rc_item=""
            for rc_item in "${root_cmds[@]}"; do
                local rkind="${rc_item%%:*}"
                local rpkg="${rc_item#*:}"
                if [[ "$rkind" == "snap" ]]; then
                    if [[ $delete_data -eq 1 ]]; then
                        joined="${joined}snap remove --purge --terminate '${rpkg}'; "
                    else
                        joined="${joined}snap remove --terminate '${rpkg}'; "
                    fi
                elif [[ "$rkind" == "apt" ]]; then
                    joined="${joined}apt-get purge -y '${rpkg}'; "
                fi
            done
            if ! out=$(pkexec /bin/bash -c "$joined" 2>&1); then
                errors="${errors}Privileged uninstall failed: ${out}\n"
            fi
        fi

        for p in "${app_paths[@]}"; do
            if [[ -e "$p" || -L "$p" ]]; then
                if ! out=$(rm -rf -- "$p" 2>&1); then
                    errors="${errors}${p}: ${out}\n"
                fi
            fi
        done

        if [[ $delete_data -eq 1 ]]; then
            for p in "${user_paths[@]}"; do
                if [[ -e "$p" || -L "$p" ]]; then
                    if ! out=$(rm -rf -- "$p" 2>&1); then
                        errors="${errors}${p}: ${out}\n"
                    fi
                fi
            done
        fi

        if [[ -n "$errors" ]]; then
            zenity --error --no-markup --title="Delete Errors" --text="Some items failed:\n\n${errors}"
        else
            zenity --info --no-markup --title="Completed" --text="Selected app(s) removed successfully."
        fi
    done
}

if [[ "$FORCE_ZENITY" -eq 0 ]] && command -v python3 >/dev/null 2>&1 && \
   python3 -c "import gi; gi.require_version('Gtk', '3.0'); from gi.repository import Gtk" >/dev/null 2>&1; then
    export APP_DELETER_START_ALL="$START_ALL"
    export APP_DELETER_DRY_RUN="$DRY_RUN"
    export APP_DELETER_THEME="$THEME_OVERRIDE"
    APP_DELETER_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
    export APP_DELETER_DIR
    exec python3 - "$@" <<'PYEOF'
import concurrent.futures
import csv
import json
import os
import re
import shlex
import shutil
import signal
import subprocess
import tempfile
import threading
import time
from dataclasses import dataclass, field
from typing import Callable, Dict, List, Optional, Sequence, Set, Tuple

import gi

gi.require_version("Gtk", "3.0")
gi.require_version("Gdk", "3.0")
from gi.repository import Gdk, GdkPixbuf, Gio, GLib, GObject, Gtk, Pango

APP_VERSION = "2.1.0"
APP_ID = "io.github.ahmedbakr78.LinuxAppDeleter"
HOME = os.path.realpath(os.path.expanduser("~"))
SETTINGS_DIR = os.path.join(HOME, ".config", "linux-app-deleter")
SETTINGS_PATH = os.path.join(SETTINGS_DIR, "settings.json")

# Snap runtime/base snaps hidden in the default "Apps" view.
SNAP_INFRA_EXACT = {
    "bare",
    "snapd",
    "gtk-common-themes",
    "cups",
    "snapd-desktop-integration",
}
SNAP_INFRA_RE = re.compile(
    r"^(core\d*|gnome-\d+.*|gnome-core\d+|mesa-\d+|kf\d+-.*|kde-frameworks-.*|wine-platform.*)$"
)

# Critical / core OS packages that must carry a loud warning if selected.
CRITICAL_APT_EXACT = {
    "apt",
    "base-files",
    "base-passwd",
    "bash",
    "coreutils",
    "dash",
    "dbus",
    "dpkg",
    "gdm3",
    "gnome-session",
    "gnome-shell",
    "init",
    "libc6",
    "login",
    "network-manager",
    "passwd",
    "polkitd",
    "python3",
    "python3-gi",
    "sudo",
    "systemd",
    "ubuntu-desktop",
    "ubuntu-desktop-minimal",
    "xorg",
    "xwayland",
    "zenity",
    "zorin-os-desktop",
    "zorin-os-standard",
}
CRITICAL_APT_PREFIXES = (
    "linux-image-",
    "linux-headers-",
    "linux-modules-",
    "zorin-os-",
    "ubuntu-",
    "xserver-xorg-core",
)

GENERIC_TOKENS = {
    "app", "apps", "application", "applications", "bin", "sh", "bash", "dash",
    "zsh", "fish", "env", "python", "python3", "perl", "ruby", "node", "nodejs",
    "java", "gjs", "flatpak", "snap", "gio", "xdg-open", "pkexec", "sudo",
    "desktop", "linux", "gnome", "kde", "gtk", "qt", "gui", "cli", "tool",
    "tools", "system", "utility", "utilities", "browser", "editor", "player",
    "viewer", "manager", "client", "server", "launcher", "start", "run",
    "wrapper", "electron", "chromium", "gapplication", "dbus-launch",
}

# Generic StartupWMClass values used by PWAs / Electron / browser wrappers.
GENERIC_WM_CLASSES = {
    "chromium",
    "chromium-browser",
    "google-chrome",
    "brave-browser",
    "microsoft-edge",
    "electron",
    "firefox",
    "mozilla",
}

# Relative paths inside HOME that must NEVER be deleted as app data.
PROTECTED_REL_PATHS = {
    "", ".", ".config", ".local", ".local/share", ".local/state", ".local/bin",
    ".cache", ".var", ".var/app", "snap", "AppImages", "Applications",
    "Desktop", "Documents", "Downloads", "Music", "Pictures", "Videos",
    "Public", "Templates", ".ssh", ".gnupg", ".pki", ".bash_history",
    ".bashrc", ".profile", ".zshrc", ".themes", ".icons", ".fonts",
    ".local/share/applications", ".local/share/icons", ".local/share/themes",
    ".local/share/fonts", ".local/share/keyrings", ".local/share/Trash",
    ".local/share/flatpak", ".local/share/gvfs-metadata",
    ".config/autostart", ".config/dconf", ".config/gtk-3.0", ".config/gtk-4.0",
    ".config/pulse", ".config/systemd", ".config/environment.d",
    ".config/mimeapps.list", ".config/linux-app-deleter",
}

# Curated mappings for well-known apps whose config/dot-dirs differ from package name.
KNOWN_DATA_HINTS: Dict[str, List[str]] = {
    "firefox": [".mozilla", ".cache/mozilla"],
    "thunderbird": [".thunderbird", ".cache/thunderbird"],
    "code": [".config/Code", ".vscode"],
    "com.visualstudio.code": [".config/Code", ".vscode"],
    "codium": [".config/VSCodium", ".vscode-oss"],
    "com.vscodium.codium": [".config/VSCodium", ".vscode-oss"],
    "com.vscodium.codium-insiders": [".config/VSCodium - Insiders", ".vscode-oss-dev"],
    "google-chrome": [".config/google-chrome", ".cache/google-chrome"],
    "google-chrome-stable": [".config/google-chrome", ".cache/google-chrome"],
    "chromium": [".config/chromium", ".cache/chromium"],
    "chromium-browser": [".config/chromium", ".cache/chromium"],
    "brave-browser": [".config/BraveSoftware", ".cache/BraveSoftware"],
    "vivaldi-stable": [".config/vivaldi", ".cache/vivaldi"],
    "com.vivaldi.vivaldi": [".config/vivaldi", ".cache/vivaldi"],
    "obsidian": [".config/obsidian"],
    "md.obsidian.obsidian": [".config/obsidian"],
    "obs-studio": [".config/obs-studio"],
    "com.obsproject.studio": [".config/obs-studio"],
    "vlc": [".config/vlc", ".local/share/vlc", ".cache/vlc"],
    "gimp": [".config/GIMP", ".cache/gimp"],
    "libreoffice": [".config/libreoffice", ".cache/libreoffice"],
    "spotify": [".config/spotify", ".cache/spotify"],
    "discord": [".config/discord", ".cache/discord"],
    "telegram-desktop": [".local/share/TelegramDesktop"],
    "org.telegram.desktop": [".local/share/TelegramDesktop"],
    "tilix": [".config/tilix"],
    "stacer": [".config/stacer"],
    "antigravity": [".config/Antigravity", ".config/antigravity", ".antigravity"],
    "browseros_neo": [".config/browser-os", ".config/browser-claw"],
    "bleachbit": [".config/bleachbit"],
    "org.bleachbit.bleachbit": [".config/bleachbit"],
    "marktext": [".config/marktext"],
    "com.github.marktext.marktext": [".config/marktext"],
    "pulsar": [".pulsar", ".config/Pulsar"],
    "dev.pulsar_edit.pulsar": [".pulsar", ".config/Pulsar"],
    "drawio": [".config/draw.io"],
    "com.jgraph.drawio.desktop": [".config/draw.io"],
    "handbrake": [".config/ghb"],
    "fr.handbrake.ghb": [".config/ghb"],
    "docker": [".docker"],
    "steam": [".steam", ".local/share/Steam"],
    "wine": [".wine"],
}

VALID_APT_NAME_RE = re.compile(r"^[a-z0-9][a-z0-9+._-]+$")
VALID_FLATPAK_ID_RE = re.compile(r"^[A-Za-z0-9_.-]+$")
VALID_SNAP_NAME_RE = re.compile(r"^[a-z0-9][a-z0-9-]+$")

LIGHT_THEME_CSS = b"""
window, dialog, .background {
    background-color: #f8fafc;
    color: #0f172a;
}
headerbar {
    background-color: #ffffff;
    color: #0f172a;
    border-bottom: 1px solid #cbd5e1;
}
headerbar button, .toolbar button {
    color: #0f172a;
}
treeview.view {
    background-color: #ffffff;
    color: #0f172a;
}
treeview.view:selected {
    background-color: #2563eb;
    color: #ffffff;
}
treeview.view header button {
    background-color: #f1f5f9;
    color: #334155;
    border-bottom: 1px solid #cbd5e1;
    font-weight: 600;
}
entry, searchentry, combobox button {
    background-color: #ffffff;
    color: #0f172a;
    border: 1px solid #cbd5e1;
}
actionbar, .inspector-pane, .stats-strip {
    background-color: #f1f5f9;
    color: #0f172a;
    border-top: 1px solid #cbd5e1;
}
.inspector-pane {
    border-top: 0;
    border-left: 1px solid #cbd5e1;
}
.inspector-card {
    background-color: #ffffff;
    border: 1px solid #cbd5e1;
    border-radius: 8px;
    padding: 8px;
}
.dry-run-active {
    background-color: #f59e0b;
    color: #000000;
    font-weight: bold;
}
.stats-strip {
    border-top: 0;
    border-bottom: 1px solid #e2e8f0;
    padding: 4px 12px;
}
"""

DARK_THEME_CSS = b"""
window, dialog, .background {
    background-color: #0b1020;
    color: #f1f5f9;
}
headerbar {
    background-color: #111827;
    color: #f8fafc;
    border-bottom: 1px solid #1e293b;
}
treeview.view {
    background-color: #0f172a;
    color: #f1f5f9;
}
treeview.view:selected {
    background-color: #2563eb;
    color: #ffffff;
}
treeview.view header button {
    background-color: #172033;
    color: #cbd5e1;
    border-bottom: 1px solid #1e293b;
    font-weight: 600;
}
entry, searchentry, combobox button {
    background-color: #131c2e;
    color: #f1f5f9;
    border: 1px solid #334155;
}
actionbar, .inspector-pane, .stats-strip {
    background-color: #111827;
    color: #f1f5f9;
    border-top: 1px solid #1e293b;
}
.inspector-pane {
    border-top: 0;
    border-left: 1px solid #1e293b;
}
.inspector-card {
    background-color: #172033;
    border: 1px solid #293548;
    border-radius: 8px;
    padding: 8px;
}
.dry-run-active {
    background-color: #e5a50a;
    color: #000000;
    font-weight: bold;
}
.stats-strip {
    border-top: 0;
    border-bottom: 1px solid #1e293b;
    padding: 4px 12px;
}
"""

APP_FEATURES_CATALOG: List[Tuple[str, str, str, str]] = [
    ("Discovery", "Flatpak System & User Engine", "Lists system and user Flatpaks with ~/.var/app sandboxes and external config detection.", "mode:apps:flatpak"),
    ("Discovery", "Snap Engine + Base Filter", "Separates desktop Snaps from runtime bases (core*, gnome-*, mesa-*) with disk size scan.", "mode:apps:snap"),
    ("Discovery", "APT Desktop & Manual Packages", "Batched dpkg -S + dpkg-query discovery across desktop apps and manual CLI packages.", "mode:all_apt"),
    ("Discovery", "AppImage & Portable Bundles", "Scans ~/AppImages, ~/Applications, ~/.local/bin, .desktop launchers, and sidecar icons.", "mode:apps:appimage"),
    ("Discovery", "Leftover / Orphan Data Scanner", "Finds uninstalled ~/.var/app/*, ~/snap/*, and broken ~/.local/share/applications/*.desktop.", "mode:leftover"),
    ("Cleaners", "Cache Sweeper Mode", "Wipes only app cache folders while keeping every application and setting intact.", "mode:caches"),
    ("Cleaners", "Unused Flatpak Runtimes", "Removes unused Flatpak runtimes and extensions (flatpak uninstall --unused) safely.", "tool:flatpak_unused"),
    ("Cleaners", "APT Autoremove & Package Cache", "Purges orphaned APT dependencies and clears /var/cache/apt/archives via pkexec.", "tool:apt_clean"),
    ("Selection", "Checkbox Multi-Selector", "Check multiple apps across sources with Select All (Ctrl+A), Space toggle, and Clear.", "action:select_all"),
    ("Selection", "Data-Only vs App-Only Control", "Toggle individual app checkboxes and per-folder data checkboxes inside confirmation.", "none"),
    ("Selection", "Hide System Packages Filter", "Filter out [system] OS packages cleanly while keeping them accessible on demand.", "action:toggle_system"),
    ("Safety", "Mandatory Confirmation Modal", "Always asks 'Do you want to delete ...?' with Cancel focused by default.", "none"),
    ("Safety", "Recoverable Trash Mode (gio)", "Move user data folders and AppImages to Trash instead of permanent deletion.", "none"),
    ("Safety", "Live Dry-Run Simulation", "Simulate any multi-delete or cache sweep with full command logging and zero disk writes.", "action:toggle_dry"),
    ("Safety", "Protected Home Path Guard", "Blocks ~, ~/.config, ~/.local/share, ~/Documents, ~/.ssh, and follows zero symlink roots.", "none"),
    ("Safety", "Running App Process Guard", "Detects live /proc processes for selected apps and offers clean SIGTERM stop first.", "none"),
    ("Speed", "Parallel Multi-Engine Scan", "Executes Flatpak, Snap, APT, AppImage, and Home scans concurrently in parallel threads.", "action:refresh"),
    ("Speed", "4-Worker Async Disk Sizer", "Scans multi-GB sandboxes asynchronously without blocking GTK rendering or search.", "none"),
    ("UI & Workflow", "White (Light) & Dark Themes", "Instant Light and Dark theme switcher persisted automatically in settings.json.", "action:toggle_theme"),
    ("UI & Workflow", "Collapsible Details Inspector", "Inspect app footprint, running status, and open or wipe individual folders inline.", "action:toggle_inspector"),
    ("UI & Workflow", "Quick Sort Presets", "Sort instantly by Name, Largest Data, Largest App, Selected First, or Source.", "none"),
    ("UI & Workflow", "Export Audit Report", "Save full app and user-data disk inventory to JSON, CSV, or Markdown.", "tool:export"),
    ("UI & Workflow", "Reverse-DNS & KDE *rc Matching", "Detects ~/.config/net.imput.* and ~/.config/*rc files while guarding generic WMClass PWAs.", "none"),
    ("UI & Workflow", "Zenity Checklist Fallback", "Full --zenity checklist workflow for minimal systems without PyGObject GTK 3.", "none"),
]


@dataclass
class DataPathItem:
    path: str
    category: str          # e.g. "Sandbox Data", "Config", "Cache", "Local Data", "AppImage", "Launcher"
    is_primary: bool       # pre-selected by default in confirmation dialog
    note: str = ""
    size_bytes: Optional[int] = None


@dataclass
class AppEntry:
    key: str
    name: str
    pkg_id: str
    source: str            # "flatpak", "snap", "apt", "appimage", "leftover"
    source_label: str      # e.g. "Flatpak (system)", "Snap", "APT", "AppImage", "Leftover Data"
    summary: str
    icon_name: str
    app_size_bytes: int
    app_files: List[DataPathItem] = field(default_factory=list)
    data_paths: List[DataPathItem] = field(default_factory=list)
    cache_paths: List[DataPathItem] = field(default_factory=list)
    installation: str = "system"     # flatpak: "system" or "user"
    is_desktop_app: bool = True
    is_system: bool = False
    is_manual_apt: bool = False
    match_tokens: Tuple[str, ...] = ()
    wm_classes: Tuple[str, ...] = ()
    exec_names: Tuple[str, ...] = ()
    search_blob: str = ""

    @property
    def total_data_bytes(self) -> Optional[int]:
        if not self.data_paths:
            return 0
        known = [d.size_bytes for d in self.data_paths if d.size_bytes is not None]
        if len(known) < len(self.data_paths):
            return None
        return sum(known)

    @property
    def total_cache_bytes(self) -> Optional[int]:
        if not self.cache_paths:
            return 0
        known = [d.size_bytes for d in self.cache_paths if d.size_bytes is not None]
        if len(known) < len(self.cache_paths):
            return None
        return sum(known)


def load_settings() -> Dict[str, object]:
    defaults: Dict[str, object] = {"theme": "light", "show_inspector": True}
    try:
        with open(SETTINGS_PATH, "r", encoding="utf-8") as fh:
            loaded = json.load(fh)
        if isinstance(loaded, dict):
            defaults.update(loaded)
    except Exception:
        pass
    return defaults


def save_settings(settings: Dict[str, object]) -> None:
    try:
        os.makedirs(SETTINGS_DIR, exist_ok=True)
        with open(SETTINGS_PATH, "w", encoding="utf-8") as fh:
            json.dump(settings, fh, indent=2)
    except OSError:
        pass


def format_bytes(num_bytes: Optional[int]) -> str:
    if num_bytes is None:
        return "Calculating..."
    if num_bytes <= 0:
        return "0 B"
    units = ("B", "KB", "MB", "GB", "TB")
    val = float(num_bytes)
    for unit in units:
        if val < 1024.0 or unit == units[-1]:
            if unit == "B":
                return f"{int(val)} B"
            if val < 10:
                return f"{val:.2f} {unit}"
            return f"{val:.1f} {unit}"
        val /= 1024.0
    return f"{num_bytes} B"


def parse_human_size(text: str) -> int:
    if not text:
        return 0
    cleaned = text.replace("\xa0", " ").strip()
    m = re.match(r"^([0-9]+(?:[.,][0-9]+)?)\s*([kKmMgGtT]?[iI]?[bB]|bytes?)?$", cleaned)
    if not m:
        return 0
    num = float(m.group(1).replace(",", "."))
    unit = (m.group(2) or "b").lower()
    mult = 1
    if unit.startswith("k"):
        mult = 1024
    elif unit.startswith("m"):
        mult = 1024 ** 2
    elif unit.startswith("g"):
        mult = 1024 ** 3
    elif unit.startswith("t"):
        mult = 1024 ** 4
    return int(num * mult)


def format_home_path(path: str) -> str:
    if path == HOME:
        return "~"
    if path.startswith(HOME + os.sep):
        return "~" + path[len(HOME):]
    return path


def is_safe_user_delete_path(path: str) -> bool:
    """Ensure a user-space path is strictly inside HOME and never a protected root."""
    if not path:
        return False
    abs_path = os.path.abspath(path)
    if not abs_path.startswith(HOME + os.sep):
        return False
    rel = os.path.relpath(abs_path, HOME)
    if rel in PROTECTED_REL_PATHS:
        return False
    top = rel.split(os.sep, 1)[0]
    if top in {"Desktop", "Documents", "Downloads", "Music", "Pictures", "Videos", "Public", "Templates", ".ssh", ".gnupg"}:
        return False
    if rel in {".local", ".config", ".cache", ".var"}:
        return False
    return True


def compute_path_size(path: str) -> int:
    """Fast recursive size calculation without following symlinks."""
    try:
        st = os.lstat(path)
    except OSError:
        return 0
    if not os.path.isdir(path) or os.path.islink(path):
        return st.st_size

    total = 0
    stack = [path]
    while stack:
        cur = stack.pop()
        try:
            with os.scandir(cur) as it:
                for entry in it:
                    try:
                        if entry.is_symlink():
                            total += entry.stat(follow_symlinks=False).st_size
                        elif entry.is_dir(follow_symlinks=False):
                            stack.append(entry.path)
                        else:
                            total += entry.stat(follow_symlinks=False).st_size
                    except OSError:
                        pass
        except OSError:
            pass
    return total


def parse_desktop_file(path: str) -> Optional[Dict[str, str]]:
    """Read key fields from a .desktop file without failing on malformed lines."""
    try:
        with open(path, "r", encoding="utf-8", errors="replace") as fh:
            lines = fh.readlines()
    except OSError:
        return None

    in_entry = False
    data: Dict[str, str] = {"_path": path}
    for raw in lines:
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        if line.startswith("["):
            if line == "[Desktop Entry]":
                in_entry = True
                continue
            elif in_entry:
                break
            else:
                continue
        if not in_entry or "=" not in line:
            continue
        k, v = line.split("=", 1)
        k = k.strip()
        v = v.strip()
        if "[" not in k and k not in data:
            data[k] = v
    return data if "Name" in data or "Exec" in data else None


def extract_exec_target(exec_line: str) -> Tuple[str, str]:
    """Extract (resolved_exe_or_basename, full_target_path_if_any) from Exec= line."""
    if not exec_line:
        return "", ""
    try:
        tokens = shlex.split(exec_line)
    except ValueError:
        tokens = exec_line.split()
    if not tokens:
        return "", ""

    idx = 0
    if os.path.basename(tokens[0]) == "env":
        idx = 1
        while idx < len(tokens) and ("=" in tokens[idx] or tokens[idx].startswith("-")):
            idx += 1

    if idx >= len(tokens):
        return "", ""

    first = tokens[idx]
    base = os.path.basename(first)

    if base in ("sh", "bash", "dash") and idx + 2 < len(tokens) and tokens[idx + 1] == "-c":
        inner = tokens[idx + 2].strip()
        try:
            inner_tokens = shlex.split(inner)
        except ValueError:
            inner_tokens = inner.split()
        if inner_tokens:
            expanded = os.path.expanduser(inner_tokens[0])
            return os.path.basename(expanded), expanded

    expanded = os.path.expanduser(first)
    return base, expanded


def make_icon_button(label: str, icon_name: str, tooltip: str = "") -> Gtk.Button:
    """Create a clean text+symbolic-icon button (zero emojis)."""
    btn = Gtk.Button(label=label)
    if icon_name:
        img = Gtk.Image.new_from_icon_name(icon_name, Gtk.IconSize.BUTTON)
        btn.set_image(img)
        btn.set_always_show_image(True)
    if tooltip:
        btn.set_tooltip_text(tooltip)
    return btn


def resolve_app_logo_path() -> Optional[str]:
    """Locate the rounded PNG application logo from local repo, user install, or system /usr."""
    app_dir = os.environ.get("APP_DELETER_DIR", "")
    candidates = [
        os.path.join(app_dir, "data", "icons", "256x256", "apps", f"{APP_ID}.png") if app_dir else "",
        os.path.join(app_dir, "docs", "assets", "logo-rounded.png") if app_dir else "",
        os.path.join(HOME, ".local", "share", "icons", "hicolor", "256x256", "apps", f"{APP_ID}.png"),
        f"/usr/share/icons/hicolor/256x256/apps/{APP_ID}.png",
        f"/usr/share/icons/hicolor/128x128/apps/{APP_ID}.png",
    ]
    for cand in candidates:
        if cand and os.path.isfile(cand):
            return cand
    return None


class IconResolver:
    def __init__(self) -> None:
        self.theme = Gtk.IconTheme.get_default()
        self._cache: Dict[Tuple[str, int], Optional[GdkPixbuf.Pixbuf]] = {}
        self.by_id: Dict[str, Gio.DesktopAppInfo] = {}
        self.by_exec: Dict[str, Gio.DesktopAppInfo] = {}

        for app in Gio.DesktopAppInfo.get_all():
            aid = app.get_id() or ""
            base = aid[:-8] if aid.endswith(".desktop") else aid
            if base:
                self.by_id[base.lower()] = app
            exe = app.get_executable()
            if exe:
                eb = os.path.basename(exe).lower()
                if eb and eb not in GENERIC_TOKENS:
                    self.by_exec.setdefault(eb, app)

    def resolve_icon_name(self, candidates: Sequence[str], fallback: str = "application-x-executable") -> str:
        for cand in candidates:
            if not cand:
                continue
            if os.path.isabs(cand):
                if os.path.isfile(cand):
                    return cand
            elif self.theme.has_icon(cand):
                return cand
        return fallback

    def get_pixbuf(self, icon_name: str, size: int = 24) -> Optional[GdkPixbuf.Pixbuf]:
        key = (icon_name, size)
        if key in self._cache:
            return self._cache[key]
        pix: Optional[GdkPixbuf.Pixbuf] = None
        try:
            if icon_name and os.path.isabs(icon_name) and os.path.isfile(icon_name):
                pix = GdkPixbuf.Pixbuf.new_from_file_at_scale(icon_name, size, size, True)
            elif icon_name:
                pix = self.theme.load_icon(icon_name, size, Gtk.IconLookupFlags.FORCE_SIZE)
        except Exception:
            try:
                pix = self.theme.load_icon("application-x-executable", size, Gtk.IconLookupFlags.FORCE_SIZE)
            except Exception:
                pix = None
        self._cache[key] = pix
        return pix


def _normalized_tokens(raw_values: Sequence[str]) -> Set[str]:
    """Generate strict normalized folder-matching tokens from app identifiers."""
    tokens: Set[str] = set()
    for val in raw_values:
        if not val:
            continue
        v = val.strip()
        if not v:
            continue
        vl = v.lower()
        if len(vl) >= 3 and vl not in GENERIC_TOKENS:
            tokens.add(vl)
        for ext in (".desktop", ".appimage"):
            if vl.endswith(ext):
                stem = vl[:-len(ext)]
                if len(stem) >= 3 and stem not in GENERIC_TOKENS:
                    tokens.add(stem)
        if "." in v:
            last = v.rsplit(".", 1)[-1].lower()
            if len(last) >= 4 and last not in GENERIC_TOKENS:
                tokens.add(last)
        hyph = re.sub(r"\s+", "-", vl)
        if len(hyph) >= 4 and hyph not in GENERIC_TOKENS:
            tokens.add(hyph)
    return tokens


def scan_home_data_dirs() -> Dict[str, List[Tuple[str, str]]]:
    """
    Index top-level folders in ~/.config, ~/.local/share, ~/.cache, ~/.local/state
    plus reverse-DNS tails and KDE *rc config files for O(1) lookup.
    """
    roots = [
        (os.path.join(HOME, ".config"), "Config"),
        (os.path.join(HOME, ".local", "share"), "Local Data"),
        (os.path.join(HOME, ".cache"), "Cache"),
        (os.path.join(HOME, ".local", "state"), "State Data"),
    ]
    index: Dict[str, List[Tuple[str, str]]] = {}
    for root_dir, cat in roots:
        if not os.path.isdir(root_dir):
            continue
        try:
            with os.scandir(root_dir) as it:
                for entry in it:
                    rel = os.path.relpath(entry.path, HOME)
                    if rel in PROTECTED_REL_PATHS:
                        continue
                    lname = entry.name.lower()
                    index.setdefault(lname, []).append((entry.path, cat))
                    if "." in lname and entry.is_dir(follow_symlinks=False):
                        tail = lname.rsplit(".", 1)[-1]
                        if len(tail) >= 5 and tail not in GENERIC_TOKENS:
                            index.setdefault(tail, []).append((entry.path, cat))
                    if cat == "Config" and lname.endswith("rc") and len(lname) >= 6 and entry.is_file(follow_symlinks=False):
                        stem = lname[:-2]
                        if stem not in GENERIC_TOKENS:
                            index.setdefault(stem, []).append((entry.path, cat))
        except OSError:
            pass
    return index


def attach_user_data_paths(
    apps: List[AppEntry],
    home_index: Dict[str, List[Tuple[str, str]]],
) -> None:
    """Find matching data/config/cache folders for every app safely."""
    native_claimed_tokens: Set[str] = set()
    for app in apps:
        if app.source in ("apt", "snap", "appimage"):
            native_claimed_tokens.update(app.match_tokens)

    for app in apps:
        if app.source == "leftover":
            continue

        seen_paths: Set[str] = set()
        items: List[DataPathItem] = []
        cache_items: List[DataPathItem] = []
        seen_cache: Set[str] = set()

        def add_cache(path: str, category: str = "Cache", note: str = "") -> None:
            abs_c = os.path.abspath(path)
            if abs_c in seen_cache or not os.path.lexists(abs_c):
                return
            if not is_safe_user_delete_path(abs_c):
                return
            seen_cache.add(abs_c)
            cache_items.append(DataPathItem(path=abs_c, category=category, is_primary=True, note=note))

        def add_item(path: str, category: str, is_primary: bool, note: str = "") -> None:
            abs_p = os.path.abspath(path)
            if abs_p in seen_paths or not os.path.lexists(abs_p):
                return
            if not is_safe_user_delete_path(abs_p):
                return
            seen_paths.add(abs_p)
            dpi = DataPathItem(path=abs_p, category=category, is_primary=is_primary, note=note)
            items.append(dpi)
            if category == "Cache" and is_primary:
                add_cache(abs_p, "Cache", note)

        for existing in list(app.data_paths):
            seen_paths.add(os.path.abspath(existing.path))
            items.append(existing)
            if existing.category == "Cache" and existing.is_primary:
                add_cache(existing.path, "Cache", existing.note)

        # Sandbox dirs + internal sandbox caches
        if app.source == "flatpak":
            fp_dir = os.path.join(HOME, ".var", "app", app.pkg_id)
            add_item(fp_dir, "Sandbox Data", True, "Flatpak app data, config & cache")
            add_cache(os.path.join(fp_dir, "cache"), "Sandbox Cache", "Flatpak internal cache")
        elif app.source == "snap":
            snap_dir = os.path.join(HOME, "snap", app.pkg_id)
            add_item(snap_dir, "Snap Data", True, "Snap user data (unchecking saves a snap snapshot)")
            add_cache(os.path.join(snap_dir, "common", ".cache"), "Snap Cache", "Snap internal cache")

        hint_keys = {app.pkg_id.lower(), app.name.lower()} | set(app.match_tokens)
        for hk in hint_keys:
            for rel_hint in KNOWN_DATA_HINTS.get(hk, []):
                cand = os.path.join(HOME, rel_hint)
                if os.path.lexists(cand):
                    cat = "Cache" if "/.cache/" in ("/" + rel_hint) else "App Data"
                    is_primary = True
                    note = ""
                    if app.source == "flatpak":
                        if any(t in native_claimed_tokens for t in app.match_tokens):
                            is_primary = False
                            note = "External host folder (another native/snap app shares this name)"
                        else:
                            is_primary = False
                            note = "External host folder outside Flatpak sandbox"
                    elif app.source == "snap" and rel_hint == ".mozilla":
                        note = "Shared Firefox profile (~/.mozilla)"
                        if any(a.source in ("apt", "flatpak") and "firefox" in a.pkg_id.lower() for a in apps):
                            is_primary = False
                            note = "Shared ~/.mozilla (another Firefox install exists)"
                    add_item(cand, cat, is_primary, note)

        for tok in sorted(app.match_tokens):
            for match_path, cat in home_index.get(tok, []):
                if app.source == "flatpak":
                    has_native = tok in native_claimed_tokens
                    note = (
                        "Shared with native/snap app - verify before deleting"
                        if has_native
                        else "Host folder outside Flatpak sandbox"
                    )
                    add_item(match_path, cat, False, note)
                else:
                    add_item(match_path, cat, True)

        for tok in sorted(app.match_tokens):
            if len(tok) >= 4 and "/" not in tok and " " not in tok:
                dot_cand = os.path.join(HOME, "." + tok)
                if os.path.isdir(dot_cand):
                    is_prim = app.source != "flatpak"
                    note = "Legacy/dot directory" if is_prim else "Host dot-directory outside Flatpak sandbox"
                    add_item(dot_cand, "Dot Data", is_prim, note)

        app.data_paths = items
        app.cache_paths = cache_items


def _fetch_flatpak_raw() -> List[Tuple[str, str, str, str, str]]:
    if not shutil.which("flatpak"):
        return []
    rows: List[Tuple[str, str, str, str, str]] = []
    try:
        out = subprocess.check_output(
            ["flatpak", "list", "--app", "--columns=name,application,origin,installation,size"],
            text=True,
            stderr=subprocess.DEVNULL,
        )
        for line in out.splitlines():
            parts = line.split("\t")
            if len(parts) < 2:
                continue
            name = parts[0].strip() or parts[1].strip()
            app_id = parts[1].strip()
            origin = parts[2].strip() if len(parts) > 2 else ""
            inst = parts[3].strip() if len(parts) > 3 else "system"
            size_str = parts[4].strip() if len(parts) > 4 else ""
            rows.append((name, app_id, origin, inst, size_str))
    except Exception:
        pass
    return rows


def _fetch_snap_raw() -> List[Tuple[str, str, str, str, int, Optional[Dict[str, str]]]]:
    if not shutil.which("snap"):
        return []
    rows: List[Tuple[str, str, str, str, int, Optional[Dict[str, str]]]] = []
    try:
        out = subprocess.check_output(
            ["snap", "list", "--color=never"],
            text=True,
            stderr=subprocess.DEVNULL,
        )
        snaps_dir = "/var/lib/snapd/snaps"
        snap_files_list = os.listdir(snaps_dir) if os.path.isdir(snaps_dir) else []
        snap_desktop_dir = "/var/lib/snapd/desktop/applications"
        snap_desk_files = sorted(os.listdir(snap_desktop_dir)) if os.path.isdir(snap_desktop_dir) else []

        for line in out.splitlines()[1:]:
            cols = line.split()
            if len(cols) < 5:
                continue
            sname = cols[0].strip()
            sver = cols[1].strip()
            spub = cols[4].strip().rstrip("*")
            snotes = cols[5].strip() if len(cols) > 5 else "-"

            snap_bytes = 0
            for fn in snap_files_list:
                if fn.startswith(sname + "_") and fn.endswith(".snap"):
                    try:
                        snap_bytes += os.path.getsize(os.path.join(snaps_dir, fn))
                    except OSError:
                        pass

            ddata = None
            for fn in snap_desk_files:
                if fn.startswith(f"{sname}_") and fn.endswith(".desktop"):
                    ddata = parse_desktop_file(os.path.join(snap_desktop_dir, fn))
                    if ddata:
                        break
            rows.append((sname, sver, spub, snotes, snap_bytes, ddata))
    except Exception:
        pass
    return rows


def _fetch_apt_raw() -> Tuple[Set[str], Dict[str, List[Dict[str, str]]], List[Tuple[str, str, str, str, str, str]]]:
    if not (shutil.which("dpkg-query") and shutil.which("dpkg")):
        return set(), {}, []
    manual_pkgs: Set[str] = set()
    if shutil.which("apt-mark"):
        try:
            mout = subprocess.check_output(["apt-mark", "showmanual"], text=True, stderr=subprocess.DEVNULL)
            manual_pkgs = {ln.strip() for ln in mout.splitlines() if ln.strip()}
        except Exception:
            pass

    desktop_files: List[str] = []
    for ddir in ("/usr/share/applications", "/usr/local/share/applications"):
        if os.path.isdir(ddir):
            try:
                for fn in sorted(os.listdir(ddir)):
                    if fn.endswith(".desktop"):
                        desktop_files.append(os.path.join(ddir, fn))
            except OSError:
                pass

    pkg_desktops: Dict[str, List[Dict[str, str]]] = {}
    for i in range(0, len(desktop_files), 300):
        chunk = desktop_files[i : i + 300]
        try:
            proc = subprocess.run(["dpkg", "-S", *chunk], capture_output=True, text=True)
            for ln in proc.stdout.splitlines():
                if ": " not in ln:
                    continue
                pkg_part, dpath = ln.split(": ", 1)
                parsed = parse_desktop_file(dpath.strip())
                if not parsed:
                    continue
                for p in pkg_part.split(","):
                    pname = p.strip().split(":", 1)[0]
                    if pname:
                        pkg_desktops.setdefault(pname, []).append(parsed)
        except Exception:
            pass

    dpkg_rows: List[Tuple[str, str, str, str, str, str]] = []
    try:
        qout = subprocess.check_output(
            [
                "dpkg-query",
                "-W",
                "-f=${Package}\t${Installed-Size}\t${Essential}\t${Priority}\t${Status}\t${binary:Summary}\n",
            ],
            text=True,
            stderr=subprocess.DEVNULL,
        )
        for ln in qout.splitlines():
            parts = ln.split("\t")
            if len(parts) >= 6:
                dpkg_rows.append(tuple(parts[:6]))  # type: ignore[arg-type]
    except Exception:
        pass
    return manual_pkgs, pkg_desktops, dpkg_rows


def _fetch_local_raw() -> Tuple[
    Dict[str, Tuple[Optional[str], Optional[Dict[str, str]]]],
    List[Tuple[str, Dict[str, str], str]],
    Set[str],
]:
    local_app_dir = os.path.join(HOME, ".local", "share", "applications")
    local_exec_map: Dict[str, Tuple[str, Dict[str, str]]] = {}
    broken_launchers: List[Tuple[str, Dict[str, str], str]] = []
    claimed_desktops: Set[str] = set()

    if os.path.isdir(local_app_dir):
        try:
            for fn in sorted(os.listdir(local_app_dir)):
                if not fn.endswith(".desktop"):
                    continue
                dpath = os.path.join(local_app_dir, fn)
                ddata = parse_desktop_file(dpath)
                if not ddata:
                    continue
                if ddata.get("NoDisplay", "").lower() == "true" or ddata.get("Hidden", "").lower() == "true":
                    continue
                exec_line = ddata.get("Exec", "")
                try_exec = os.path.expanduser(ddata.get("TryExec", ""))
                exe_base, exe_target = extract_exec_target(exec_line)

                if exe_base in ("flatpak", "snap", "gapplication", "xdg-open"):
                    continue

                target_check = try_exec or exe_target
                if target_check and os.path.isabs(target_check):
                    if target_check.startswith(HOME + os.sep) and is_safe_user_delete_path(target_check):
                        if os.path.exists(target_check):
                            local_exec_map[os.path.realpath(target_check)] = (dpath, ddata)
                        else:
                            broken_launchers.append((dpath, ddata, target_check))
                elif target_check and not target_check.startswith("/usr"):
                    if not shutil.which(exe_base):
                        broken_launchers.append((dpath, ddata, target_check))
        except OSError:
            pass

    discovered_binaries: Dict[str, Tuple[Optional[str], Optional[Dict[str, str]]]] = {}
    for exe_real, (dpath, ddata) in local_exec_map.items():
        discovered_binaries[exe_real] = (dpath, ddata)
        claimed_desktops.add(os.path.abspath(dpath))

    for scan_dir in (
        os.path.join(HOME, "AppImages"),
        os.path.join(HOME, "Applications"),
        os.path.join(HOME, ".local", "bin"),
    ):
        if not os.path.isdir(scan_dir):
            continue
        for root, dirs, files in os.walk(scan_dir):
            rel_depth = os.path.relpath(root, scan_dir)
            depth = 0 if rel_depth == "." else rel_depth.count(os.sep) + 1
            dirs[:] = [d for d in dirs if d not in (".icons", "squashfs-root", "__pycache__", ".git")]
            if depth >= 2:
                dirs[:] = []
            for fn in files:
                if fn.lower().endswith(".appimage"):
                    fpath = os.path.realpath(os.path.join(root, fn))
                    if fpath not in discovered_binaries:
                        discovered_binaries[fpath] = (None, None)

    return discovered_binaries, broken_launchers, claimed_desktops


def _build_search_blob(app: AppEntry) -> str:
    return " ".join([
        app.name.lower(),
        app.pkg_id.lower(),
        app.summary.lower(),
        app.source_label.lower(),
        *(format_home_path(d.path).lower() for d in app.data_paths),
        *(format_home_path(f.path).lower() for f in app.app_files),
    ])


def discover_apps(icon_resolver: IconResolver) -> List[AppEntry]:
    """Discover Flatpak, Snap, APT, AppImage/Local apps, and Leftover data in parallel."""
    with concurrent.futures.ThreadPoolExecutor(max_workers=5) as pool:
        fut_fp = pool.submit(_fetch_flatpak_raw)
        fut_snap = pool.submit(_fetch_snap_raw)
        fut_apt = pool.submit(_fetch_apt_raw)
        fut_local = pool.submit(_fetch_local_raw)
        fut_home = pool.submit(scan_home_data_dirs)

        flatpak_raw = fut_fp.result()
        snap_raw = fut_snap.result()
        manual_pkgs, pkg_desktops, dpkg_rows = fut_apt.result()
        discovered_binaries, broken_launchers, claimed_home_desktop_paths = fut_local.result()
        home_index = fut_home.result()

    apps: List[AppEntry] = []
    installed_flatpak_ids: Set[str] = set()
    installed_snap_names: Set[str] = set()

    # 1. Flatpak Apps
    for name, app_id, origin, inst, size_str in flatpak_raw:
        installed_flatpak_ids.add(app_id)
        dinfo = icon_resolver.by_id.get(app_id.lower())
        icon_cands = [app_id]
        summary = f"{app_id} ({origin})" if origin else app_id
        if dinfo:
            if dinfo.get_icon():
                icon_cands.insert(0, dinfo.get_icon().to_string() or "")
            desc = dinfo.get_description()
            if desc:
                summary = f"{app_id} - {desc}"

        apps.append(
            AppEntry(
                key=f"flatpak:{inst}:{app_id}",
                name=name,
                pkg_id=app_id,
                source="flatpak",
                source_label=f"Flatpak ({inst})",
                summary=summary,
                icon_name=icon_resolver.resolve_icon_name(icon_cands),
                app_size_bytes=parse_human_size(size_str),
                installation=inst if inst in ("system", "user") else "system",
                is_desktop_app=True,
                is_system=False,
                match_tokens=tuple(sorted(_normalized_tokens([app_id, name]))),
            )
        )

    # 2. Snap Apps
    for sname, sver, spub, snotes, snap_bytes, ddata in snap_raw:
        installed_snap_names.add(sname)
        is_infra = (
            snotes in ("base", "snapd")
            or sname in SNAP_INFRA_EXACT
            or bool(SNAP_INFRA_RE.match(sname))
        )
        display_name = sname
        icon_cands = [sname]
        if ddata:
            if ddata.get("Name"):
                display_name = ddata["Name"]
            if ddata.get("Icon"):
                icon_cands.insert(0, ddata["Icon"])

        apps.append(
            AppEntry(
                key=f"snap:{sname}",
                name=display_name,
                pkg_id=sname,
                source="snap",
                source_label="Snap (base)" if is_infra else "Snap",
                summary=f"v{sver} · Publisher: {spub}",
                icon_name=icon_resolver.resolve_icon_name(icon_cands),
                app_size_bytes=snap_bytes,
                is_desktop_app=not is_infra,
                is_system=is_infra,
                match_tokens=tuple(sorted(_normalized_tokens([sname, display_name]))),
            )
        )

    # 3. APT / DEB Packages
    for pkg, size_kb_str, essential, priority, status, summary in dpkg_rows:
        if "install ok installed" not in status:
            continue
        is_manual = pkg in manual_pkgs
        dlist = pkg_desktops.get(pkg, [])
        visible_dlist = [
            d for d in dlist if d.get("NoDisplay", "").lower() != "true" and d.get("Hidden", "").lower() != "true"
        ]
        if not visible_dlist and not is_manual:
            continue

        try:
            app_bytes = int(size_kb_str) * 1024
        except ValueError:
            app_bytes = 0

        is_system = (
            essential.lower() == "yes"
            or priority.lower() in ("required", "important")
            or pkg in CRITICAL_APT_EXACT
            or pkg.startswith(CRITICAL_APT_PREFIXES)
        )

        display_name = pkg
        icon_cands: List[str] = [pkg]
        token_inputs: List[str] = [pkg]
        exec_names: List[str] = []
        wm_classes: List[str] = []

        chosen_desktop = visible_dlist[0] if visible_dlist else (dlist[0] if dlist else None)
        if chosen_desktop:
            if chosen_desktop.get("Name"):
                display_name = chosen_desktop["Name"]
            if chosen_desktop.get("Icon"):
                icon_cands.insert(0, chosen_desktop["Icon"])
            if chosen_desktop.get("StartupWMClass"):
                wm = chosen_desktop["StartupWMClass"]
                wm_classes.append(wm)
                if wm.lower() not in GENERIC_WM_CLASSES:
                    token_inputs.append(wm)
            exe_base, _ = extract_exec_target(chosen_desktop.get("Exec", ""))
            if exe_base:
                exec_names.append(exe_base)
                token_inputs.append(exe_base)
            dfile_base = os.path.basename(chosen_desktop.get("_path", ""))
            if dfile_base:
                token_inputs.append(dfile_base)
        token_inputs.append(display_name)

        is_desktop_app = bool(visible_dlist)
        apps.append(
            AppEntry(
                key=f"apt:{pkg}",
                name=display_name,
                pkg_id=pkg,
                source="apt",
                source_label="APT" if is_desktop_app else "APT (CLI/pkg)",
                summary=f"{pkg} - {summary}" if display_name != pkg and summary else (summary or pkg),
                icon_name=icon_resolver.resolve_icon_name(icon_cands),
                app_size_bytes=app_bytes,
                is_desktop_app=is_desktop_app,
                is_system=is_system,
                is_manual_apt=is_manual,
                match_tokens=tuple(sorted(_normalized_tokens(token_inputs))),
                wm_classes=tuple(wm_classes),
                exec_names=tuple(exec_names),
            )
        )

    # 4. AppImage & Local Portable Apps
    apps_root = os.path.realpath(os.path.join(HOME, "Applications"))
    for exe_real, (dpath, ddata) in sorted(discovered_binaries.items()):
        if not os.path.exists(exe_real):
            continue
        exe_size = 0
        try:
            exe_size = os.path.getsize(exe_real)
        except OSError:
            pass

        base_fn = os.path.basename(exe_real)
        stem = re.sub(r"\.appimage$", "", base_fn, flags=re.IGNORECASE)
        display_name = (ddata.get("Name") if ddata else None) or stem
        is_appimage = base_fn.lower().endswith(".appimage") or bool(ddata and "X-AppImage-Name" in ddata)

        icon_cands = [stem]
        if ddata and ddata.get("Icon"):
            icon_cands.insert(0, ddata["Icon"])

        extra_paths: List[DataPathItem] = []
        parent_inside_apps = None
        if exe_real.startswith(apps_root + os.sep):
            rel_parts = os.path.relpath(exe_real, apps_root).split(os.sep)
            if len(rel_parts) >= 2:
                cand_dir = os.path.join(apps_root, rel_parts[0])
                if os.path.isdir(cand_dir):
                    parent_inside_apps = cand_dir
                    extra_paths.append(
                        DataPathItem(path=cand_dir, category="App Bundle", is_primary=True, note="Local application directory")
                    )
                    exe_size = compute_path_size(cand_dir)

        if not parent_inside_apps:
            extra_paths.append(
                DataPathItem(
                    path=exe_real,
                    category="AppImage" if is_appimage else "Executable",
                    is_primary=True,
                    size_bytes=exe_size,
                )
            )

        if dpath and os.path.exists(dpath):
            extra_paths.append(
                DataPathItem(path=dpath, category="Launcher", is_primary=True, note="Desktop shortcut")
            )
            if ddata and ddata.get("Icon") and os.path.isabs(ddata["Icon"]):
                icon_p = os.path.realpath(ddata["Icon"])
                icons_roots = (
                    os.path.realpath(os.path.join(HOME, "AppImages", ".icons")),
                    os.path.realpath(os.path.join(HOME, ".local", "share", "icons")),
                )
                if any(icon_p.startswith(ir + os.sep) for ir in icons_roots) and os.path.isfile(icon_p):
                    extra_paths.append(
                        DataPathItem(path=icon_p, category="Icon", is_primary=True, note="Launcher icon file")
                    )

        token_inputs = [stem, display_name, base_fn]
        if ddata:
            wm = ddata.get("StartupWMClass", "")
            if wm and wm.lower() not in GENERIC_WM_CLASSES:
                token_inputs.append(wm)
            if ddata.get("X-AppImage-Name"):
                token_inputs.append(ddata["X-AppImage-Name"])
        clean_stem = re.sub(r"(\.appimage)?_[0-9a-f]{5,}$", "", stem, flags=re.IGNORECASE)
        if clean_stem:
            token_inputs.append(clean_stem)

        apps.append(
            AppEntry(
                key=f"local:{exe_real}",
                name=display_name,
                pkg_id=format_home_path(exe_real),
                source="appimage",
                source_label="AppImage" if is_appimage else "Local App",
                summary=format_home_path(exe_real),
                icon_name=icon_resolver.resolve_icon_name(icon_cands),
                app_size_bytes=exe_size,
                app_files=extra_paths,
                is_desktop_app=True,
                is_system=False,
                match_tokens=tuple(sorted(_normalized_tokens(token_inputs))),
            )
        )

    # 5. Attach home data & caches
    attach_user_data_paths(apps, home_index)

    # 6. Leftover Data
    var_app_dir = os.path.join(HOME, ".var", "app")
    if os.path.isdir(var_app_dir):
        try:
            for fn in sorted(os.listdir(var_app_dir)):
                if fn in installed_flatpak_ids:
                    continue
                full = os.path.join(var_app_dir, fn)
                if not os.path.isdir(full) or not is_safe_user_delete_path(full):
                    continue
                apps.append(
                    AppEntry(
                        key=f"leftover:flatpak:{fn}",
                        name=f"{fn} (Leftover Data)",
                        pkg_id=fn,
                        source="leftover",
                        source_label="Leftover Flatpak Data",
                        summary=f"Uninstalled Flatpak data in {format_home_path(full)}",
                        icon_name=icon_resolver.resolve_icon_name([fn, "folder"]),
                        app_size_bytes=0,
                        data_paths=[
                            DataPathItem(
                                path=full,
                                category="Leftover Sandbox",
                                is_primary=True,
                                note="Flatpak is not installed",
                            )
                        ],
                        is_desktop_app=False,
                        is_system=False,
                    )
                )
        except OSError:
            pass

    snap_home_dir = os.path.join(HOME, "snap")
    if os.path.isdir(snap_home_dir):
        try:
            for fn in sorted(os.listdir(snap_home_dir)):
                if fn in installed_snap_names or fn.startswith("."):
                    continue
                full = os.path.join(snap_home_dir, fn)
                if not os.path.isdir(full) or not is_safe_user_delete_path(full):
                    continue
                apps.append(
                    AppEntry(
                        key=f"leftover:snap:{fn}",
                        name=f"{fn} (Leftover Snap Data)",
                        pkg_id=fn,
                        source="leftover",
                        source_label="Leftover Snap Data",
                        summary=f"Uninstalled Snap data in {format_home_path(full)}",
                        icon_name=icon_resolver.resolve_icon_name([fn, "folder"]),
                        app_size_bytes=0,
                        data_paths=[
                            DataPathItem(
                                path=full,
                                category="Leftover Snap",
                                is_primary=True,
                                note="Snap is not installed",
                            )
                        ],
                        is_desktop_app=False,
                        is_system=False,
                    )
                )
        except OSError:
            pass

    for dpath, ddata, missing_target in broken_launchers:
        if os.path.abspath(dpath) in claimed_home_desktop_paths:
            continue
        if not is_safe_user_delete_path(dpath):
            continue
        dname = ddata.get("Name") or os.path.basename(dpath)
        apps.append(
            AppEntry(
                key=f"leftover:desktop:{dpath}",
                name=f"{dname} (Broken Launcher)",
                pkg_id=os.path.basename(dpath),
                source="leftover",
                source_label="Broken .desktop",
                summary=f"Target missing: {format_home_path(missing_target)}",
                icon_name=icon_resolver.resolve_icon_name([ddata.get("Icon", ""), "dialog-warning"]),
                app_size_bytes=0,
                data_paths=[
                    DataPathItem(
                        path=dpath,
                        category="Broken Launcher",
                        is_primary=True,
                        note=f"Points to missing {format_home_path(missing_target)}",
                    )
                ],
                is_desktop_app=False,
                is_system=False,
            )
        )

    for app in apps:
        app.search_blob = _build_search_blob(app)

    return apps


def find_running_pids_for_apps(selected_apps: Sequence[AppEntry]) -> List[Tuple[int, str]]:
    """Return [(pid, label), ...] for running user processes matching any selected app."""
    uid = os.getuid()
    self_pid = os.getpid()
    matches: List[Tuple[int, str]] = []

    flatpak_ids = {a.pkg_id.lower(): a.name for a in selected_apps if a.source == "flatpak"}
    snap_names = {a.pkg_id.lower(): a.name for a in selected_apps if a.source == "snap"}
    exec_targets = {}
    for a in selected_apps:
        if a.source == "appimage":
            exec_targets[os.path.realpath(a.pkg_id.replace("~", HOME, 1)) if a.pkg_id.startswith("~") else a.pkg_id] = a.name
        for ex in a.exec_names:
            if ex.lower() not in GENERIC_TOKENS and len(ex) >= 3:
                exec_targets[ex.lower()] = a.name
        if a.source == "apt" and a.pkg_id.lower() not in GENERIC_TOKENS and len(a.pkg_id) >= 4:
            exec_targets[a.pkg_id.lower()] = a.name

    try:
        ps_out = subprocess.check_output(["ps", "-u", str(uid), "-o", "pid=,comm="], text=True)
    except Exception:
        return []

    for line in ps_out.splitlines():
        parts = line.split(None, 1)
        if len(parts) < 2:
            continue
        try:
            pid = int(parts[0])
        except ValueError:
            continue
        if pid == self_pid:
            continue
        comm = parts[1].strip().lower()
        try:
            with open(f"/proc/{pid}/cgroup", "r", encoding="utf-8", errors="replace") as fh:
                cg = fh.read()
        except OSError:
            cg = ""
        try:
            with open(f"/proc/{pid}/cmdline", "rb") as fh:
                raw_cmd = fh.read()
            cmd_parts = [p.decode("utf-8", errors="replace") for p in raw_cmd.split(b"\x00") if p]
        except OSError:
            cmd_parts = []

        matched_label = None
        for fid, aname in flatpak_ids.items():
            if fid in cg.lower():
                matched_label = aname
                break
        if not matched_label:
            for sname, aname in snap_names.items():
                if f"snap.{sname}." in cg.lower():
                    matched_label = aname
                    break
        if not matched_label and cmd_parts:
            exe0 = cmd_parts[0]
            exe0_base = os.path.basename(exe0).lower()
            if exe0_base in exec_targets:
                matched_label = exec_targets[exe0_base]
            else:
                for p in cmd_parts[:2]:
                    if p in exec_targets:
                        matched_label = exec_targets[p]
                        break
        if not matched_label and comm in exec_targets:
            matched_label = exec_targets[comm]

        if matched_label:
            matches.append((pid, matched_label))

    return matches


class ConfirmDeleteDialog(Gtk.Dialog):
    """Explicit confirmation dialog listing every app and data/cache path with checkboxes."""

    def __init__(
        self,
        parent: Gtk.Window,
        selected_apps: Sequence[AppEntry],
        running_pids: Sequence[Tuple[int, str]],
        dry_run: bool,
        cache_only: bool = False,
        data_only: bool = False,
    ) -> None:
        if dry_run:
            title = "Simulate Cache Sweep (Dry Run)" if cache_only else "Simulate Delete (Dry Run)"
        else:
            title = "Confirm Cache Sweep" if cache_only else "Confirm App & Data Deletion"
        super().__init__(title=title, transient_for=parent, modal=True)
        self.set_default_size(740, 580)
        self.selected_apps = list(selected_apps)
        self.dry_run = dry_run
        self.cache_only = cache_only
        self.data_only = data_only
        self.app_checks: Dict[str, Gtk.CheckButton] = {}
        self.data_checks: List[Tuple[AppEntry, DataPathItem, Gtk.CheckButton]] = []

        content = self.get_content_area()
        content.set_spacing(10)
        content.set_border_width(14)

        if cache_only:
            if len(selected_apps) == 1:
                q_text = f'Do you want to sweep caches for "{selected_apps[0].name}"? (App stays installed)'
            else:
                q_text = f"Do you want to sweep caches for these {len(selected_apps)} apps? (Apps stay installed)"
        elif data_only:
            if len(selected_apps) == 1:
                q_text = f'Do you want to wipe user data for "{selected_apps[0].name}"? (App stays installed)'
            else:
                q_text = f"Do you want to wipe user data for these {len(selected_apps)} apps? (Apps stay installed)"
        else:
            if len(selected_apps) == 1:
                q_text = f'Do you want to delete "{selected_apps[0].name}" and its data?'
            else:
                q_text = f"Do you want to delete these {len(selected_apps)} items and their data?"

        hdr_box = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=10)
        icon_name = "dialog-warning" if (not cache_only and not data_only and any(a.is_system for a in selected_apps)) else "user-trash-full"
        hdr_icon = Gtk.Image.new_from_icon_name(icon_name, Gtk.IconSize.DIALOG)
        hdr_box.pack_start(hdr_icon, False, False, 0)

        hdr_vbox = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=3)
        q_lbl = Gtk.Label()
        q_lbl.set_markup(f"<span size='large' weight='bold'>{GLib.markup_escape_text(q_text)}</span>")
        q_lbl.set_xalign(0.0)
        q_lbl.set_line_wrap(True)
        hdr_vbox.pack_start(q_lbl, False, False, 0)

        sub = "Review every checked item below. Only checked entries will be removed."
        if dry_run:
            sub = "[DRY RUN MODE] Nothing on your system will be modified."
        sub_lbl = Gtk.Label(label=sub)
        sub_lbl.set_xalign(0.0)
        sub_lbl.get_style_context().add_class("dim-label")
        hdr_vbox.pack_start(sub_lbl, False, False, 0)
        hdr_box.pack_start(hdr_vbox, True, True, 0)
        content.pack_start(hdr_box, False, False, 0)

        if not cache_only and not data_only and any(a.is_system for a in selected_apps):
            sys_names = ", ".join(a.name for a in selected_apps if a.is_system)
            warn = Gtk.Label()
            warn.set_markup(
                f"<span foreground='#e01b24' weight='bold'>WARNING:</span> "
                f"Core OS / runtime item(s) selected ({GLib.markup_escape_text(sys_names)}). "
                f"Removing these can break your desktop or system!"
            )
            warn.set_xalign(0.0)
            warn.set_line_wrap(True)
            content.pack_start(warn, False, False, 0)

        self.chk_stop_running: Optional[Gtk.CheckButton] = None
        if running_pids and not cache_only:
            run_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=4)
            run_lbl = Gtk.Label()
            run_lbl.set_markup(
                f"<span foreground='#b45309' weight='bold'>Running right now:</span> "
                f"{len(running_pids)} active process(es) detected."
            )
            run_lbl.set_xalign(0.0)
            run_box.pack_start(run_lbl, False, False, 0)
            self.chk_stop_running = Gtk.CheckButton(
                label=f"Close {len(running_pids)} running process(es) cleanly (SIGTERM) before deleting"
            )
            self.chk_stop_running.set_active(True)
            run_box.pack_start(self.chk_stop_running, False, False, 0)
            content.pack_start(run_box, False, False, 0)

        scrolled = Gtk.ScrolledWindow()
        scrolled.set_policy(Gtk.PolicyType.NEVER, Gtk.PolicyType.AUTOMATIC)
        scrolled.set_vexpand(True)

        list_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=8)
        list_box.set_border_width(6)
        scrolled.add(list_box)

        uninstallable = [] if (cache_only or data_only) else [a for a in selected_apps if a.source != "leftover"]
        if uninstallable:
            app_hdr = Gtk.Label()
            app_hdr.set_markup("<b>Applications to Uninstall</b>")
            app_hdr.set_xalign(0.0)
            list_box.pack_start(app_hdr, False, False, 0)

            for app in uninstallable:
                if app.source == "appimage":
                    files_desc = ", ".join(format_home_path(f.path) for f in app.app_files)
                    lbl = f"Remove {app.name} ({app.source_label}: {files_desc}) - {format_bytes(app.app_size_bytes)}"
                else:
                    lbl = f"Uninstall {app.name} [{app.source_label}: {app.pkg_id}] - {format_bytes(app.app_size_bytes)}"
                chk = Gtk.CheckButton()
                lbl_w = Gtk.Label(label=lbl)
                lbl_w.set_xalign(0.0)
                lbl_w.set_line_wrap(True)
                chk.add(lbl_w)
                chk.set_active(True)
                chk.connect("toggled", lambda *_: self._update_total_label())
                self.app_checks[app.key] = chk
                list_box.pack_start(chk, False, False, 0)

        all_data_entries: List[Tuple[AppEntry, DataPathItem]] = []
        for app in selected_apps:
            source_items = app.cache_paths if cache_only else app.data_paths
            for d in source_items:
                if d.size_bytes is None:
                    d.size_bytes = compute_path_size(d.path)
                all_data_entries.append((app, d))

        if all_data_entries:
            data_hdr_row = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
            data_hdr = Gtk.Label()
            hdr_title = "<b>Cache Directories</b>" if cache_only else "<b>User Data, Config, Cache &amp; Files</b>"
            data_hdr.set_markup(hdr_title)
            data_hdr.set_xalign(0.0)
            data_hdr_row.pack_start(data_hdr, True, True, 0)

            btn_all = make_icon_button("Select All Data", "edit-select-all-symbolic")
            btn_all.connect("clicked", lambda *_: self._set_all_data(True))
            btn_none = make_icon_button("Clear Data Selection" if (cache_only or data_only) else "App Only (No Data)", "edit-clear-symbolic")
            btn_none.connect("clicked", lambda *_: self._set_all_data(False))
            data_hdr_row.pack_end(btn_none, False, False, 0)
            data_hdr_row.pack_end(btn_all, False, False, 0)
            list_box.pack_start(data_hdr_row, False, False, 4)

            for app, item in all_data_entries:
                pretty_path = format_home_path(item.path)
                sz = format_bytes(item.size_bytes)
                prefix = f"[{app.name}] " if len(selected_apps) > 1 else ""
                note_txt = f" - {item.note}" if item.note else ""
                chk = Gtk.CheckButton()
                lbl = Gtk.Label()
                lbl.set_markup(
                    f"{GLib.markup_escape_text(prefix)}"
                    f"<b>{GLib.markup_escape_text(pretty_path)}</b>  "
                    f"<span size='small' alpha='75%'>({GLib.markup_escape_text(item.category)} · {sz}"
                    f"{GLib.markup_escape_text(note_txt)})</span>"
                )
                lbl.set_xalign(0.0)
                lbl.set_line_wrap(True)
                chk.add(lbl)
                chk.set_active(True if cache_only else item.is_primary)
                chk.connect("toggled", lambda *_: self._update_total_label())
                self.data_checks.append((app, item, chk))
                list_box.pack_start(chk, False, False, 0)
        else:
            msg = "No separate cache directories found." if cache_only else "No separate user data folders found in your home directory."
            no_data = Gtk.Label(label=msg)
            no_data.set_xalign(0.0)
            no_data.get_style_context().add_class("dim-label")
            list_box.pack_start(no_data, False, False, 4)

        frame = Gtk.Frame()
        frame.add(scrolled)
        content.pack_start(frame, True, True, 0)

        opts_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=4)
        self.chk_trash = Gtk.CheckButton(label="Move user data folders to Trash instead of permanently deleting (recoverable)")
        self.chk_trash.set_active(False)
        opts_box.pack_start(self.chk_trash, False, False, 0)

        self.chk_autoremove: Optional[Gtk.CheckButton] = None
        if uninstallable and any(a.source == "apt" for a in uninstallable):
            self.chk_autoremove = Gtk.CheckButton(
                label="Also purge unused APT dependencies (apt-get autoremove --purge)"
            )
            self.chk_autoremove.set_active(False)
            opts_box.pack_start(self.chk_autoremove, False, False, 0)

        content.pack_start(opts_box, False, False, 0)

        self.total_lbl = Gtk.Label()
        self.total_lbl.set_xalign(0.0)
        content.pack_start(self.total_lbl, False, False, 0)

        cancel_btn = self.add_button("Cancel", Gtk.ResponseType.CANCEL)
        if dry_run:
            confirm_label = "Run Dry-Run Simulation"
        elif cache_only:
            confirm_label = "Sweep Selected Caches"
        elif data_only:
            confirm_label = "Wipe Selected Data"
        else:
            confirm_label = "Delete Selected"

        del_btn = self.add_button(confirm_label, Gtk.ResponseType.ACCEPT)
        if not dry_run:
            del_btn.get_style_context().add_class("destructive-action")
        self.del_btn = del_btn

        self._update_total_label()
        self.set_default_response(Gtk.ResponseType.CANCEL)
        cancel_btn.grab_focus()
        self.show_all()

    def _set_all_data(self, state: bool) -> None:
        for _app, _item, chk in self.data_checks:
            chk.set_active(state)

    def _update_total_label(self) -> None:
        app_bytes = sum(
            a.app_size_bytes
            for a in self.selected_apps
            if a.key in self.app_checks and self.app_checks[a.key].get_active()
        )
        data_bytes = sum(
            (item.size_bytes or 0)
            for _app, item, chk in self.data_checks
            if chk.get_active()
        )
        total = app_bytes + data_bytes
        any_checked = any(c.get_active() for c in self.app_checks.values()) or any(
            c.get_active() for _, _, c in self.data_checks
        )
        if hasattr(self, "del_btn"):
            self.del_btn.set_sensitive(any_checked)
        self.total_lbl.set_markup(
            f"<b>Estimated space to free: {format_bytes(total)}</b> "
            f"<span size='small' alpha='75%'>(Apps: {format_bytes(app_bytes)} + Data/Files: {format_bytes(data_bytes)})</span>"
        )

    def get_plan(self) -> Dict[str, object]:
        uninstall_apps = [
            a for a in self.selected_apps if a.key in self.app_checks and self.app_checks[a.key].get_active()
        ]
        delete_items = [
            (app, item) for app, item, chk in self.data_checks if chk.get_active()
        ]
        return {
            "uninstall_apps": uninstall_apps,
            "delete_items": delete_items,
            "use_trash": self.chk_trash.get_active(),
            "autoremove": bool(self.chk_autoremove and self.chk_autoremove.get_active()),
            "stop_running": bool(self.chk_stop_running and self.chk_stop_running.get_active()),
        }


class ProgressDialog(Gtk.Dialog):
    """Non-blocking progress dialog that streams deletion logs live."""

    def __init__(self, parent: Gtk.Window, title: str) -> None:
        super().__init__(title=title, transient_for=parent, modal=True)
        self.set_default_size(660, 400)
        self.set_deletable(False)

        content = self.get_content_area()
        content.set_spacing(8)
        content.set_border_width(12)

        self.status_lbl = Gtk.Label(label="Preparing...")
        self.status_lbl.set_xalign(0.0)
        content.pack_start(self.status_lbl, False, False, 0)

        self.progress = Gtk.ProgressBar()
        content.pack_start(self.progress, False, False, 0)

        self.buffer = Gtk.TextBuffer()
        tv = Gtk.TextView(buffer=self.buffer)
        tv.set_editable(False)
        tv.set_monospace(True)
        tv.set_wrap_mode(Gtk.WrapMode.WORD_CHAR)
        scrolled = Gtk.ScrolledWindow()
        scrolled.set_policy(Gtk.PolicyType.AUTOMATIC, Gtk.PolicyType.AUTOMATIC)
        scrolled.set_vexpand(True)
        scrolled.add(tv)
        self.text_view = tv
        content.pack_start(scrolled, True, True, 0)

        self.close_btn = self.add_button("Close", Gtk.ResponseType.CLOSE)
        self.close_btn.set_sensitive(False)
        self.show_all()

    def log(self, text: str) -> None:
        end_iter = self.buffer.get_end_iter()
        self.buffer.insert(end_iter, text + "\n")
        mark = self.buffer.create_mark(None, self.buffer.get_end_iter(), False)
        self.text_view.scroll_to_mark(mark, 0.0, True, 0.0, 1.0)

    def set_status(self, text: str, frac: Optional[float] = None) -> None:
        self.status_lbl.set_text(text)
        if frac is None:
            self.progress.pulse()
        else:
            self.progress.set_fraction(max(0.0, min(1.0, frac)))

    def finish(self, summary_text: str) -> None:
        self.set_status(summary_text, 1.0)
        self.set_deletable(True)
        self.close_btn.set_sensitive(True)
        self.close_btn.grab_focus()


class FeaturesDialog(Gtk.Dialog):
    """In-app searchable catalog of all features with one-click action buttons."""

    def __init__(self, parent: "AppDeleterWindow") -> None:
        super().__init__(title=f"All Features - App & Data Deleter v{APP_VERSION}", transient_for=parent, modal=True)
        self.set_default_size(780, 580)
        self.parent_win = parent

        content = self.get_content_area()
        content.set_spacing(10)
        content.set_border_width(14)

        hdr_row = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=12)
        logo_p = resolve_app_logo_path()
        if logo_p:
            try:
                pix = GdkPixbuf.Pixbuf.new_from_file_at_scale(logo_p, 48, 48, True)
                hdr_row.pack_start(Gtk.Image.new_from_pixbuf(pix), False, False, 0)
            except Exception:
                pass
        hdr = Gtk.Label()
        hdr.set_markup(
            f"<span size='large' weight='bold'>Complete Feature List ({len(APP_FEATURES_CATALOG)} Built-In Capabilities)</span>\n"
            f"<span size='small' alpha='75%'>Everything included free with zero external pip dependencies. Use action buttons to jump straight to any feature.</span>"
        )
        hdr.set_xalign(0.0)
        hdr_row.pack_start(hdr, True, True, 0)
        content.pack_start(hdr_row, False, False, 0)

        self.search = Gtk.SearchEntry()
        self.search.set_placeholder_text("Filter features by keyword (e.g. cache, flatpak, trash, theme, export)...")
        self.search.connect("search-changed", lambda *_: self._render_rows())
        content.pack_start(self.search, False, False, 0)

        scrolled = Gtk.ScrolledWindow()
        scrolled.set_policy(Gtk.PolicyType.NEVER, Gtk.PolicyType.AUTOMATIC)
        scrolled.set_vexpand(True)
        self.list_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=8)
        self.list_box.set_border_width(4)
        scrolled.add(self.list_box)
        content.pack_start(scrolled, True, True, 0)

        close_btn = self.add_button("Close", Gtk.ResponseType.CLOSE)
        close_btn.grab_focus()
        self._render_rows()
        self.show_all()

    def _render_rows(self) -> None:
        for child in self.list_box.get_children():
            self.list_box.remove(child)

        q = self.search.get_text().strip().lower()
        grouped: Dict[str, List[Tuple[str, str, str]]] = {}
        for cat, title, desc, action in APP_FEATURES_CATALOG:
            if q and q not in f"{cat} {title} {desc}".lower():
                continue
            grouped.setdefault(cat, []).append((title, desc, action))

        for cat, entries in grouped.items():
            cat_lbl = Gtk.Label()
            cat_lbl.set_markup(f"<b>{GLib.markup_escape_text(cat)}</b>")
            cat_lbl.set_xalign(0.0)
            self.list_box.pack_start(cat_lbl, False, False, 4)

            for title, desc, action in entries:
                card = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=10)
                card.get_style_context().add_class("inspector-card")
                txt_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=2)
                t_lbl = Gtk.Label()
                t_lbl.set_markup(f"<b>{GLib.markup_escape_text(title)}</b>")
                t_lbl.set_xalign(0.0)
                d_lbl = Gtk.Label(label=desc)
                d_lbl.set_xalign(0.0)
                d_lbl.set_line_wrap(True)
                d_lbl.get_style_context().add_class("dim-label")
                txt_box.pack_start(t_lbl, False, False, 0)
                txt_box.pack_start(d_lbl, False, False, 0)
                card.pack_start(txt_box, True, True, 0)

                if action != "none":
                    act_btn = make_icon_button("Open / Run", "go-next-symbolic")
                    act_btn.connect("clicked", lambda _b, act=action: self._trigger_action(act))
                    card.pack_end(act_btn, False, False, 0)

                self.list_box.pack_start(card, False, False, 0)

        self.list_box.show_all()

    def _trigger_action(self, action: str) -> None:
        self.response(Gtk.ResponseType.CLOSE)
        self.parent_win.trigger_feature_action(action)


class CleanToolsDialog(Gtk.Dialog):
    """Quick cleanup tools dialog (Cache Sweeper, Unused Flatpak Runtimes, APT Clean, Export)."""

    def __init__(self, parent: "AppDeleterWindow") -> None:
        super().__init__(title="Power Cleanup & Maintenance Tools", transient_for=parent, modal=True)
        self.set_default_size(600, 440)
        self.parent_win = parent

        content = self.get_content_area()
        content.set_spacing(10)
        content.set_border_width(14)

        hdr = Gtk.Label()
        hdr.set_markup(
            "<span size='large' weight='bold'>System &amp; App Cleanup Tools</span>\n"
            "<span size='small' alpha='75%'>Every destructive tool asks for confirmation first and respects Dry Run mode.</span>"
        )
        hdr.set_xalign(0.0)
        content.pack_start(hdr, False, False, 0)

        tools = [
            (
                "Sweep All App Caches Only",
                "Open the Caches view and select apps whose cache folders should be cleared without uninstalling.",
                "edit-clear-all-symbolic",
                "Open Caches",
                lambda: self._run_and_close("mode:caches"),
            ),
            (
                "Find Orphan & Leftover App Data",
                "Scan ~/.var/app, ~/snap, and ~/.local/share/applications for leftovers from removed apps.",
                "edit-find-symbolic",
                "View Leftovers",
                lambda: self._run_and_close("mode:leftover"),
            ),
            (
                "Clean Unused Flatpak Runtimes",
                "Run 'flatpak uninstall --unused' preview and remove orphaned runtimes/SDKs after confirmation.",
                "system-software-update-symbolic",
                "Clean Runtimes",
                lambda: self._run_and_close("tool:flatpak_unused"),
            ),
            (
                "APT Autoremove & Package Cache Clean",
                "Purge unused APT dependencies (autoremove --purge) and clear cached .deb files (apt-get clean).",
                "utilities-terminal-symbolic",
                "Run APT Clean",
                lambda: self._run_and_close("tool:apt_clean"),
            ),
            (
                "Export Disk & App Audit Report",
                "Export all discovered apps, sizes, and detected data directories to JSON, CSV, or Markdown.",
                "document-save-symbolic",
                "Export Report",
                lambda: self._run_and_close("tool:export"),
            ),
        ]

        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=8)
        for title, desc, icon_name, btn_lbl, handler in tools:
            card = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=10)
            card.get_style_context().add_class("inspector-card")
            tbox = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=2)
            t = Gtk.Label()
            t.set_markup(f"<b>{GLib.markup_escape_text(title)}</b>")
            t.set_xalign(0.0)
            d = Gtk.Label(label=desc)
            d.set_xalign(0.0)
            d.set_line_wrap(True)
            d.get_style_context().add_class("dim-label")
            tbox.pack_start(t, False, False, 0)
            tbox.pack_start(d, False, False, 0)
            card.pack_start(tbox, True, True, 0)

            btn = make_icon_button(btn_lbl, icon_name)
            btn.connect("clicked", lambda _b, fn=handler: fn())
            card.pack_end(btn, False, False, 0)
            box.pack_start(card, False, False, 0)

        content.pack_start(box, True, True, 0)
        close_btn = self.add_button("Close", Gtk.ResponseType.CLOSE)
        close_btn.grab_focus()
        self.show_all()

    def _run_and_close(self, action: str) -> None:
        self.response(Gtk.ResponseType.CLOSE)
        self.parent_win.trigger_feature_action(action)


class AppDeleterWindow(Gtk.Window):
    COL_KEY = 0
    COL_SELECTED = 1
    COL_ICON = 2
    COL_NAME_MARKUP = 3
    COL_NAME_SORT = 4
    COL_SOURCE = 5
    COL_APP_SIZE_TEXT = 6
    COL_APP_SIZE_VAL = 7
    COL_DATA_SIZE_TEXT = 8
    COL_DATA_SIZE_VAL = 9
    COL_DATA_PREVIEW = 10

    MODE_APPS = "apps"
    MODE_ALL_APT = "all_apt"
    MODE_CACHES = "caches"
    MODE_LEFTOVER = "leftover"

    def __init__(self, start_all: bool = False, dry_run: bool = False, theme_override: str = "") -> None:
        super().__init__(title="App & Data Deleter")
        self.set_default_size(1220, 690)
        self.set_position(Gtk.WindowPosition.CENTER)

        self.settings = load_settings()
        if theme_override in ("light", "dark"):
            self.theme_mode = theme_override
        else:
            self.theme_mode = str(self.settings.get("theme", "light"))
            if self.theme_mode not in ("light", "dark"):
                self.theme_mode = "light"

        self.dry_run = dry_run
        self.mode = self.MODE_ALL_APT if start_all else self.MODE_APPS
        self.source_filter = "all"
        self.hide_system = False
        self.show_inspector = bool(self.settings.get("show_inspector", True))
        self.icon_resolver = IconResolver()
        logo_p = resolve_app_logo_path()
        if logo_p:
            try:
                self.set_icon_from_file(logo_p)
            except Exception:
                pass
        elif self.icon_resolver.theme.has_icon(APP_ID):
            self.set_icon_name(APP_ID)
        else:
            for win_icon in ("user-trash-full", "system-software-install"):
                if self.icon_resolver.theme.has_icon(win_icon):
                    self.set_icon_name(win_icon)
                    break

        self.apps: List[AppEntry] = []
        self.apps_by_key: Dict[str, AppEntry] = {}
        self.checked_keys: Set[str] = set()
        self.size_cache: Dict[str, int] = {}
        self._css_provider: Optional[Gtk.CssProvider] = None
        self._scan_gen = 0
        self._closing = False
        self._syncing_theme_buttons = False

        self.connect("destroy", self._on_destroy)
        self._build_ui()
        self._apply_theme(self.theme_mode, persist=False)
        self.refresh_apps()

    def _on_destroy(self, *_args: object) -> None:
        self._closing = True

    def _apply_theme(self, mode: str, persist: bool = True) -> None:
        self.theme_mode = "dark" if mode == "dark" else "light"
        is_dark = self.theme_mode == "dark"

        gtk_settings = Gtk.Settings.get_default()
        if gtk_settings is not None:
            gtk_settings.set_property("gtk-application-prefer-dark-theme", is_dark)

        screen = Gdk.Screen.get_default()
        if self._css_provider is not None and screen is not None:
            Gtk.StyleContext.remove_provider_for_screen(screen, self._css_provider)

        provider = Gtk.CssProvider()
        provider.load_from_data(DARK_THEME_CSS if is_dark else LIGHT_THEME_CSS)
        if screen is not None:
            Gtk.StyleContext.add_provider_for_screen(
                screen,
                provider,
                Gtk.STYLE_PROVIDER_PRIORITY_USER,
            )
        self._css_provider = provider

        self._syncing_theme_buttons = True
        if is_dark:
            self.btn_theme_dark.set_active(True)
        else:
            self.btn_theme_light.set_active(True)
        self._syncing_theme_buttons = False

        if persist:
            self.settings["theme"] = self.theme_mode
            save_settings(self.settings)

        # Re-render row markup colors for crisp contrast in the active theme
        if self.apps:
            treeiter = self.store.get_iter_first()
            while treeiter is not None:
                key = self.store.get_value(treeiter, self.COL_KEY)
                app = self.apps_by_key.get(key)
                if app:
                    self.store.set_value(treeiter, self.COL_NAME_MARKUP, self._format_row_markup(app))
                treeiter = self.store.iter_next(treeiter)
            self._update_inspector()

    def _format_row_markup(self, app: AppEntry) -> str:
        esc_name = GLib.markup_escape_text(app.name)
        esc_id = GLib.markup_escape_text(app.pkg_id)
        sys_color = "#f59e0b" if self.theme_mode == "dark" else "#b45309"
        if app.is_system:
            return (
                f"<b>{esc_name}</b> "
                f"<span size='small' foreground='{sys_color}' weight='bold'>[system]</span> "
                f"<span size='small' alpha='70%'>{esc_id}</span>"
            )
        if app.name.lower() != app.pkg_id.lower():
            return f"<b>{esc_name}</b> <span size='small' alpha='70%'>({esc_id})</span>"
        return f"<b>{esc_name}</b>"

    def _build_ui(self) -> None:
        self.header = Gtk.HeaderBar(title="App & Data Deleter")
        self.header.set_show_close_button(True)
        self.set_titlebar(self.header)

        # Left view switcher
        mode_box = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL)
        mode_box.get_style_context().add_class("linked")

        self.btn_mode_apps = Gtk.RadioButton.new_with_label(None, "Apps")
        self.btn_mode_apps.set_mode(False)
        self.btn_mode_apps.set_tooltip_text("Desktop applications (Flatpak, Snap, APT, AppImage)")

        self.btn_mode_all_apt = Gtk.RadioButton.new_with_label_from_widget(self.btn_mode_apps, "All APT")
        self.btn_mode_all_apt.set_mode(False)
        self.btn_mode_all_apt.set_tooltip_text("Include manually installed CLI & system APT packages")

        self.btn_mode_caches = Gtk.RadioButton.new_with_label_from_widget(self.btn_mode_apps, "Caches")
        self.btn_mode_caches.set_mode(False)
        self.btn_mode_caches.set_tooltip_text("Sweep only app caches without uninstalling apps")

        self.btn_mode_leftover = Gtk.RadioButton.new_with_label_from_widget(self.btn_mode_apps, "Leftovers")
        self.btn_mode_leftover.set_mode(False)
        self.btn_mode_leftover.set_tooltip_text("Orphan app folders & broken launchers from uninstalled apps")

        if self.mode == self.MODE_ALL_APT:
            self.btn_mode_all_apt.set_active(True)
        else:
            self.btn_mode_apps.set_active(True)

        self.btn_mode_apps.connect("toggled", self._on_mode_changed)
        self.btn_mode_all_apt.connect("toggled", self._on_mode_changed)
        self.btn_mode_caches.connect("toggled", self._on_mode_changed)
        self.btn_mode_leftover.connect("toggled", self._on_mode_changed)

        mode_box.pack_start(self.btn_mode_apps, False, False, 0)
        mode_box.pack_start(self.btn_mode_all_apt, False, False, 0)
        mode_box.pack_start(self.btn_mode_caches, False, False, 0)
        mode_box.pack_start(self.btn_mode_leftover, False, False, 0)
        self.header.pack_start(mode_box)

        # Right HeaderBar controls
        refresh_btn = Gtk.Button.new_from_icon_name("view-refresh-symbolic", Gtk.IconSize.BUTTON)
        refresh_btn.set_tooltip_text("Rescan apps, data paths & sizes (F5)")
        refresh_btn.connect("clicked", lambda *_: self.refresh_apps())
        self.header.pack_end(refresh_btn)

        # Light / Dark Theme Switcher
        theme_box = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL)
        theme_box.get_style_context().add_class("linked")
        self.btn_theme_light = Gtk.RadioButton.new_with_label(None, "Light")
        self.btn_theme_light.set_mode(False)
        self.btn_theme_light.set_image(Gtk.Image.new_from_icon_name("weather-clear-symbolic", Gtk.IconSize.BUTTON))
        self.btn_theme_light.set_always_show_image(True)
        self.btn_theme_light.set_tooltip_text("White / Light Mode")

        self.btn_theme_dark = Gtk.RadioButton.new_with_label_from_widget(self.btn_theme_light, "Dark")
        self.btn_theme_dark.set_mode(False)
        self.btn_theme_dark.set_image(Gtk.Image.new_from_icon_name("weather-clear-night-symbolic", Gtk.IconSize.BUTTON))
        self.btn_theme_dark.set_always_show_image(True)
        self.btn_theme_dark.set_tooltip_text("Dark Mode")

        self.btn_theme_light.connect("toggled", self._on_theme_toggled)
        theme_box.pack_start(self.btn_theme_light, False, False, 0)
        theme_box.pack_start(self.btn_theme_dark, False, False, 0)
        self.header.pack_end(theme_box)

        # Dry Run live toggle
        self.dry_btn = Gtk.ToggleButton(label="Dry Run")
        self.dry_btn.set_image(Gtk.Image.new_from_icon_name("system-run-symbolic", Gtk.IconSize.BUTTON))
        self.dry_btn.set_always_show_image(True)
        self.dry_btn.set_active(self.dry_run)
        if self.dry_run:
            self.dry_btn.get_style_context().add_class("dry-run-active")
        self.dry_btn.set_tooltip_text("Simulate deletions safely without modifying anything")
        self.dry_btn.connect("toggled", self._on_dry_run_toggled)
        self.header.pack_end(self.dry_btn)

        # Inspector toggle
        self.inspector_btn = Gtk.ToggleButton(label="Inspector")
        self.inspector_btn.set_image(Gtk.Image.new_from_icon_name("document-properties-symbolic", Gtk.IconSize.BUTTON))
        self.inspector_btn.set_always_show_image(True)
        self.inspector_btn.set_active(self.show_inspector)
        self.inspector_btn.set_tooltip_text("Toggle app & data details side panel")
        self.inspector_btn.connect("toggled", self._on_inspector_toggled)
        self.header.pack_end(self.inspector_btn)

        # Tools & Features buttons
        self.tools_btn = make_icon_button("Tools", "edit-clear-all-symbolic", "Cleanup & audit tools")
        self.tools_btn.connect("clicked", lambda *_: self._open_tools_dialog())
        self.header.pack_end(self.tools_btn)

        self.features_btn = make_icon_button("Features", "view-list-symbolic", "Browse all built-in features")
        self.features_btn.connect("clicked", lambda *_: self._open_features_dialog())
        self.header.pack_end(self.features_btn)

        vbox = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=0)
        self.add(vbox)

        # Search + Filters + Multi-select toolbar
        bar = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        bar.set_border_width(8)

        self.search_entry = Gtk.SearchEntry()
        self.search_entry.set_placeholder_text("Search app name, package ID, or data path (Ctrl+F)...")
        self.search_entry.connect("search-changed", self._on_filter_changed)
        bar.pack_start(self.search_entry, True, True, 0)

        sel_box = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL)
        sel_box.get_style_context().add_class("linked")
        self.btn_select_all = make_icon_button("Select All", "edit-select-all-symbolic", "Check all visible non-system apps (Ctrl+A)")
        self.btn_select_all.connect("clicked", lambda *_: self._select_all_visible())
        self.btn_clear_sel = make_icon_button("Clear", "edit-clear-symbolic", "Uncheck all selected apps")
        self.btn_clear_sel.set_sensitive(False)
        self.btn_clear_sel.connect("clicked", lambda *_: self._clear_checked())
        sel_box.pack_start(self.btn_select_all, False, False, 0)
        sel_box.pack_start(self.btn_clear_sel, False, False, 0)
        bar.pack_end(sel_box, False, False, 0)

        self.hide_sys_btn = Gtk.ToggleButton(label="Hide System")
        self.hide_sys_btn.set_tooltip_text("Hide [system] core OS & runtime packages")
        self.hide_sys_btn.connect("toggled", self._on_hide_sys_toggled)
        bar.pack_end(self.hide_sys_btn, False, False, 0)

        self.sort_combo = Gtk.ComboBoxText()
        self.sort_combo.append("name_asc", "Sort: Name (A-Z)")
        self.sort_combo.append("data_desc", "Sort: Largest Data")
        self.sort_combo.append("app_desc", "Sort: Largest App")
        self.sort_combo.append("sel_desc", "Sort: Checked First")
        self.sort_combo.append("src_asc", "Sort: Source")
        self.sort_combo.set_active_id("name_asc")
        self.sort_combo.connect("changed", self._on_sort_combo_changed)
        bar.pack_end(self.sort_combo, False, False, 0)

        self.source_combo = Gtk.ComboBoxText()
        self.source_combo.append("all", "All Sources")
        self.source_combo.append("flatpak", "Flatpak")
        self.source_combo.append("snap", "Snap")
        self.source_combo.append("apt", "APT (.deb)")
        self.source_combo.append("appimage", "AppImage / Local")
        self.source_combo.set_active_id("all")
        self.source_combo.connect("changed", self._on_source_combo_changed)
        bar.pack_end(self.source_combo, False, False, 0)

        vbox.pack_start(bar, False, False, 0)

        # Stats Dashboard Strip
        stats_box = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=12)
        stats_box.get_style_context().add_class("stats-strip")
        self.stats_label = Gtk.Label(label="Scanning applications and disk usage...")
        self.stats_label.set_xalign(0.0)
        stats_box.pack_start(self.stats_label, True, True, 0)
        vbox.pack_start(stats_box, False, False, 0)

        # TreeView model chain
        self.store = Gtk.ListStore(
            str,               # COL_KEY
            bool,              # COL_SELECTED
            GdkPixbuf.Pixbuf,  # COL_ICON
            str,               # COL_NAME_MARKUP
            str,               # COL_NAME_SORT
            str,               # COL_SOURCE
            str,               # COL_APP_SIZE_TEXT
            GObject.TYPE_INT64, # COL_APP_SIZE_VAL
            str,               # COL_DATA_SIZE_TEXT
            GObject.TYPE_INT64, # COL_DATA_SIZE_VAL
            str,               # COL_DATA_PREVIEW
        )
        self.filter_model = self.store.filter_new()
        self.filter_model.set_visible_func(self._filter_visible_func)
        self.sort_model = Gtk.TreeModelSort(model=self.filter_model)
        self.sort_model.set_sort_column_id(self.COL_NAME_SORT, Gtk.SortType.ASCENDING)

        self.tree = Gtk.TreeView(model=self.sort_model)
        self.tree.set_headers_visible(True)
        self.tree.set_enable_search(False)
        self.tree.set_has_tooltip(True)
        self.tree.connect("query-tooltip", self._on_query_tooltip)
        self.tree.connect("row-activated", self._on_row_activated)

        sel = self.tree.get_selection()
        sel.set_mode(Gtk.SelectionMode.MULTIPLE)
        sel.connect("changed", self._on_selection_changed)

        # Clean zero-emoji Select column header
        toggle_ren = Gtk.CellRendererToggle()
        toggle_ren.set_activatable(True)
        toggle_ren.connect("toggled", self._on_cell_toggled)
        col_sel = Gtk.TreeViewColumn("Select", toggle_ren, active=self.COL_SELECTED)
        col_sel.set_sort_column_id(self.COL_SELECTED)
        col_sel.set_alignment(0.5)
        col_sel.set_min_width(58)
        self.tree.append_column(col_sel)

        col_app = Gtk.TreeViewColumn("Application")
        col_app.set_expand(True)
        col_app.set_resizable(True)
        col_app.set_min_width(240)
        col_app.set_sort_column_id(self.COL_NAME_SORT)

        pix_ren = Gtk.CellRendererPixbuf()
        pix_ren.set_padding(4, 3)
        col_app.pack_start(pix_ren, False)
        col_app.add_attribute(pix_ren, "pixbuf", self.COL_ICON)

        txt_ren = Gtk.CellRendererText()
        txt_ren.set_property("ellipsize", Pango.EllipsizeMode.END)
        col_app.pack_start(txt_ren, True)
        col_app.add_attribute(txt_ren, "markup", self.COL_NAME_MARKUP)
        self.tree.append_column(col_app)

        self.tree.append_column(self._make_col("Source", self.COL_SOURCE, self.COL_SOURCE, 0.0, 120))
        self.tree.append_column(self._make_col("App Size", self.COL_APP_SIZE_TEXT, self.COL_APP_SIZE_VAL, 1.0, 90))
        self.tree.append_column(self._make_col("Data Size", self.COL_DATA_SIZE_TEXT, self.COL_DATA_SIZE_VAL, 1.0, 95))

        col_data = self._make_col("Detected Data Paths", self.COL_DATA_PREVIEW, self.COL_DATA_PREVIEW, 0.0, 230, ellipsize=True)
        col_data.set_expand(True)
        self.tree.append_column(col_data)

        self.scrolled = Gtk.ScrolledWindow()
        self.scrolled.set_policy(Gtk.PolicyType.AUTOMATIC, Gtk.PolicyType.AUTOMATIC)
        self.scrolled.add(self.tree)

        # Collapsible Inspector Side Panel
        self.inspector_scroll = Gtk.ScrolledWindow()
        self.inspector_scroll.set_policy(Gtk.PolicyType.NEVER, Gtk.PolicyType.AUTOMATIC)
        self.inspector_scroll.set_size_request(330, -1)
        self.inspector_scroll.get_style_context().add_class("inspector-pane")

        self.inspector_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=10)
        self.inspector_box.set_border_width(12)
        self.inspector_scroll.add(self.inspector_box)

        self.paned = Gtk.Paned(orientation=Gtk.Orientation.HORIZONTAL)
        self.paned.pack1(self.scrolled, True, True)
        self.paned.pack2(self.inspector_scroll, False, False)
        vbox.pack_start(self.paned, True, True, 0)

        # Bottom ActionBar
        action_bar = Gtk.ActionBar()
        self.status_label = Gtk.Label(label="Check multiple apps (or click/Space) to delete with their data")
        self.status_label.set_ellipsize(Pango.EllipsizeMode.END)
        self.status_label.set_xalign(0.0)
        action_bar.pack_start(self.status_label)

        self.delete_btn = make_icon_button("Delete App + Data...", "user-trash-symbolic", "Delete selected apps and user data (asks confirmation)")
        self.delete_btn.get_style_context().add_class("destructive-action")
        self.delete_btn.set_sensitive(False)
        self.delete_btn.connect("clicked", lambda *_: self.confirm_and_delete_selected())
        action_bar.pack_end(self.delete_btn)

        self.sweep_cache_btn = make_icon_button("Sweep Cache...", "edit-clear-all-symbolic", "Clear only cache directories for selected apps")
        self.sweep_cache_btn.set_sensitive(False)
        self.sweep_cache_btn.connect("clicked", lambda *_: self.confirm_and_sweep_caches())
        action_bar.pack_end(self.sweep_cache_btn)

        self.open_data_btn = make_icon_button("Open Folder", "folder-open-symbolic", "Open the first detected user data folder")
        self.open_data_btn.set_sensitive(False)
        self.open_data_btn.connect("clicked", lambda *_: self._open_selected_data_folder())
        action_bar.pack_end(self.open_data_btn)

        self.export_btn = make_icon_button("Export", "document-save-symbolic", "Export disk & app report (JSON/CSV/Markdown)")
        self.export_btn.connect("clicked", lambda *_: self._export_report())
        action_bar.pack_end(self.export_btn)

        vbox.pack_end(action_bar, False, False, 0)
        self.connect("key-press-event", self._on_key_press)
        self.inspector_scroll.set_visible(self.show_inspector)

    def _make_col(
        self,
        title: str,
        text_col: int,
        sort_col: int,
        align: float = 0.0,
        width: int = 100,
        ellipsize: bool = False,
    ) -> Gtk.TreeViewColumn:
        ren = Gtk.CellRendererText()
        ren.set_property("xalign", align)
        if ellipsize:
            ren.set_property("ellipsize", Pango.EllipsizeMode.END)
        col = Gtk.TreeViewColumn(title, ren, text=text_col)
        col.set_sort_column_id(sort_col)
        col.set_resizable(True)
        col.set_min_width(width)
        col.set_alignment(align)
        return col

    def _on_theme_toggled(self, _btn: Gtk.RadioButton) -> None:
        if self._syncing_theme_buttons:
            return
        mode = "light" if self.btn_theme_light.get_active() else "dark"
        self._apply_theme(mode, persist=True)

    def _on_dry_run_toggled(self, btn: Gtk.ToggleButton) -> None:
        self.dry_run = btn.get_active()
        ctx = btn.get_style_context()
        if self.dry_run:
            ctx.add_class("dry-run-active")
        else:
            ctx.remove_class("dry-run-active")
        self._update_subtitle()

    def _on_inspector_toggled(self, btn: Gtk.ToggleButton) -> None:
        self.show_inspector = btn.get_active()
        self.inspector_scroll.set_visible(self.show_inspector)
        self.settings["show_inspector"] = self.show_inspector
        save_settings(self.settings)
        if self.show_inspector:
            self._update_inspector()

    def _on_hide_sys_toggled(self, btn: Gtk.ToggleButton) -> None:
        self.hide_system = btn.get_active()
        self.filter_model.refilter()
        self._update_subtitle()
        self._update_stats_strip()

    def _on_sort_combo_changed(self, combo: Gtk.ComboBoxText) -> None:
        sid = combo.get_active_id() or "name_asc"
        mapping = {
            "name_asc": (self.COL_NAME_SORT, Gtk.SortType.ASCENDING),
            "data_desc": (self.COL_DATA_SIZE_VAL, Gtk.SortType.DESCENDING),
            "app_desc": (self.COL_APP_SIZE_VAL, Gtk.SortType.DESCENDING),
            "sel_desc": (self.COL_SELECTED, Gtk.SortType.DESCENDING),
            "src_asc": (self.COL_SOURCE, Gtk.SortType.ASCENDING),
        }
        col_id, order = mapping.get(sid, (self.COL_NAME_SORT, Gtk.SortType.ASCENDING))
        self.sort_model.set_sort_column_id(col_id, order)

    def _on_key_press(self, _w: Gtk.Widget, event: Gdk.EventKey) -> bool:
        ctrl = bool(event.state & Gdk.ModifierType.CONTROL_MASK)
        if ctrl and event.keyval in (Gdk.KEY_f, Gdk.KEY_F):
            self.search_entry.grab_focus()
            return True
        if ctrl and event.keyval in (Gdk.KEY_a, Gdk.KEY_A) and self.tree.has_focus():
            self._select_all_visible()
            return True
        if event.keyval == Gdk.KEY_space and self.tree.has_focus():
            self._toggle_highlighted_checks()
            return True
        if event.keyval == Gdk.KEY_F5 or (ctrl and event.keyval in (Gdk.KEY_r, Gdk.KEY_R)):
            self.refresh_apps()
            return True
        if event.keyval == Gdk.KEY_Delete and self.tree.has_focus():
            if self.delete_btn.get_sensitive():
                self.confirm_and_delete_selected()
            return True
        if event.keyval == Gdk.KEY_Escape and self.search_entry.get_text():
            self.search_entry.set_text("")
            return True
        return False

    def _on_mode_changed(self, _btn: Gtk.RadioButton) -> None:
        if self.btn_mode_apps.get_active():
            new_mode = self.MODE_APPS
        elif self.btn_mode_all_apt.get_active():
            new_mode = self.MODE_ALL_APT
        elif self.btn_mode_caches.get_active():
            new_mode = self.MODE_CACHES
        else:
            new_mode = self.MODE_LEFTOVER

        if new_mode != self.mode:
            self.mode = new_mode
            self.source_combo.set_sensitive(self.mode != self.MODE_LEFTOVER)
            self._refresh_store_mode_values()
            self.filter_model.refilter()
            if self.mode == self.MODE_CACHES:
                self.sort_combo.set_active_id("data_desc")
            self._update_subtitle()
            self._update_stats_strip()
            self._update_selection_ui()

    def _refresh_store_mode_values(self) -> None:
        """Update displayed Data Size column to show Cache Size when in Caches mode."""
        treeiter = self.store.get_iter_first()
        while treeiter is not None:
            key = self.store.get_value(treeiter, self.COL_KEY)
            app = self.apps_by_key.get(key)
            if app:
                sz = app.total_cache_bytes if self.mode == self.MODE_CACHES else app.total_data_bytes
                self.store.set_value(treeiter, self.COL_DATA_SIZE_TEXT, format_bytes(sz) if sz is not None else "...")
                self.store.set_value(treeiter, self.COL_DATA_SIZE_VAL, sz if sz is not None else -1)
                self.store.set_value(treeiter, self.COL_DATA_PREVIEW, self._format_data_preview(app))
            treeiter = self.store.iter_next(treeiter)

    def _on_source_combo_changed(self, combo: Gtk.ComboBoxText) -> None:
        self.source_filter = combo.get_active_id() or "all"
        self.filter_model.refilter()
        self._update_subtitle()
        self._update_stats_strip()

    def _on_filter_changed(self, _entry: Gtk.SearchEntry) -> None:
        self.filter_model.refilter()
        self._update_subtitle()
        self._update_stats_strip()

    def _filter_visible_func(self, model: Gtk.TreeModel, treeiter: Gtk.TreeIter, _data: object) -> bool:
        key = model.get_value(treeiter, self.COL_KEY)
        app = self.apps_by_key.get(key)
        if not app:
            return False

        if self.hide_system and app.is_system:
            return False

        if self.mode == self.MODE_APPS:
            if app.source == "leftover" or not app.is_desktop_app:
                return False
            if self.source_filter != "all" and app.source != self.source_filter:
                return False
        elif self.mode == self.MODE_ALL_APT:
            if app.source != "apt" or not (app.is_manual_apt or app.is_desktop_app):
                return False
        elif self.mode == self.MODE_CACHES:
            if not app.cache_paths:
                return False
            if self.source_filter != "all" and app.source != self.source_filter:
                return False
        elif self.mode == self.MODE_LEFTOVER:
            if app.source != "leftover":
                return False

        query = self.search_entry.get_text().strip().lower()
        if not query:
            return True
        return query in app.search_blob

    def _format_data_preview(self, app: AppEntry) -> str:
        items = app.cache_paths if self.mode == self.MODE_CACHES else app.data_paths
        if not items:
            return "/etc (apt purge)" if app.source == "apt" else "None detected"
        names = [format_home_path(d.path) for d in items[:2]]
        extra = f" (+{len(items) - 2} more)" if len(items) > 2 else ""
        return ", ".join(names) + extra

    def refresh_apps(self) -> None:
        self._scan_gen += 1
        gen = self._scan_gen
        self.size_cache.clear()

        t0 = time.monotonic()
        self.apps = discover_apps(self.icon_resolver)
        self._discover_ms = int((time.monotonic() - t0) * 1000)
        self.apps_by_key = {a.key: a for a in self.apps}
        self.checked_keys.intersection_update(self.apps_by_key.keys())

        self.store.clear()
        for app in self.apps:
            pix = self.icon_resolver.get_pixbuf(app.icon_name, 22)
            app_sz_txt = format_bytes(app.app_size_bytes) if app.app_size_bytes > 0 else "-"
            data_sz = app.total_cache_bytes if self.mode == self.MODE_CACHES else app.total_data_bytes
            data_sz_txt = format_bytes(data_sz) if data_sz is not None else "..."
            data_sz_val = data_sz if data_sz is not None else -1

            self.store.append([
                app.key,
                app.key in self.checked_keys,
                pix,
                self._format_row_markup(app),
                app.name.lower(),
                app.source_label,
                app_sz_txt,
                app.app_size_bytes,
                data_sz_txt,
                data_sz_val,
                self._format_data_preview(app),
            ])

        self._update_subtitle()
        self._update_stats_strip()
        self._update_selection_ui()
        self._start_background_size_scan(gen)

    def _start_background_size_scan(self, gen: int) -> None:
        """Scan user data & cache sizes asynchronously across 4 worker threads."""
        targets = [a for a in self.apps if a.data_paths or a.cache_paths]
        cache_lock = threading.Lock()

        def scan_one(app: AppEntry) -> Tuple[str, int, int]:
            if self._closing or gen != self._scan_gen:
                return app.key, 0, 0
            all_items = list(app.data_paths) + list(app.cache_paths)
            for item in all_items:
                if self._closing or gen != self._scan_gen:
                    return app.key, 0, 0
                if item.size_bytes is None:
                    with cache_lock:
                        cached = self.size_cache.get(item.path)
                    if cached is None:
                        cached = compute_path_size(item.path)
                        with cache_lock:
                            self.size_cache[item.path] = cached
                    item.size_bytes = cached
            data_total = sum((d.size_bytes or 0) for d in app.data_paths)
            cache_total = sum((c.size_bytes or 0) for c in app.cache_paths)
            return app.key, data_total, cache_total

        def coordinator() -> None:
            pending_updates: Dict[str, Tuple[int, int]] = {}
            with concurrent.futures.ThreadPoolExecutor(max_workers=4) as pool:
                futures = [pool.submit(scan_one, app) for app in targets]
                for fut in concurrent.futures.as_completed(futures):
                    if self._closing or gen != self._scan_gen:
                        return
                    try:
                        key, dtotal, ctotal = fut.result()
                    except Exception:
                        continue
                    pending_updates[key] = (dtotal, ctotal)
                    if len(pending_updates) >= 12:
                        batch = dict(pending_updates)
                        pending_updates.clear()
                        GLib.idle_add(self._apply_batch_size_updates, gen, batch)
            if pending_updates and not self._closing and gen == self._scan_gen:
                GLib.idle_add(self._apply_batch_size_updates, gen, pending_updates)

        threading.Thread(target=coordinator, daemon=True).start()

    def _apply_batch_size_updates(self, gen: int, updates: Dict[str, Tuple[int, int]]) -> bool:
        if self._closing or gen != self._scan_gen:
            return False
        treeiter = self.store.get_iter_first()
        touched_checked = False
        while treeiter is not None:
            key = self.store.get_value(treeiter, self.COL_KEY)
            if key in updates:
                dtotal, ctotal = updates[key]
                shown = ctotal if self.mode == self.MODE_CACHES else dtotal
                self.store.set_value(treeiter, self.COL_DATA_SIZE_TEXT, format_bytes(shown))
                self.store.set_value(treeiter, self.COL_DATA_SIZE_VAL, shown)
                if key in self.checked_keys:
                    touched_checked = True
            treeiter = self.store.iter_next(treeiter)
        self._update_stats_strip()
        if touched_checked:
            self._update_selection_ui()
        if self.show_inspector:
            self._update_inspector()
        return False

    def _update_subtitle(self) -> None:
        visible = self.filter_model.iter_n_children(None)
        mode_noun = {
            self.MODE_APPS: "desktop apps",
            self.MODE_ALL_APT: "APT packages",
            self.MODE_CACHES: "apps with cache",
            self.MODE_LEFTOVER: "leftover items",
        }[self.mode]
        parts = [f"{visible} {mode_noun}"]
        if self.checked_keys:
            parts.append(f"{len(self.checked_keys)} checked")
        if self.dry_run:
            parts.append("DRY RUN")
        self.header.set_subtitle(" · ".join(parts))

    def _update_stats_strip(self) -> None:
        vis_apps: List[AppEntry] = []
        treeiter = self.filter_model.get_iter_first()
        while treeiter is not None:
            key = self.filter_model.get_value(treeiter, self.COL_KEY)
            app = self.apps_by_key.get(key)
            if app:
                vis_apps.append(app)
            treeiter = self.filter_model.iter_next(treeiter)

        app_sum = sum(a.app_size_bytes for a in vis_apps)
        if self.mode == self.MODE_CACHES:
            known_d = [a.total_cache_bytes for a in vis_apps if a.total_cache_bytes is not None]
            data_lbl = "Caches"
        else:
            known_d = [a.total_data_bytes for a in vis_apps if a.total_data_bytes is not None]
            data_lbl = "User Data"
        data_txt = format_bytes(sum(known_d)) if len(known_d) == len(vis_apps) else f"{format_bytes(sum(known_d))} (scanning...)"
        scan_ms = getattr(self, "_discover_ms", 0)
        self.stats_label.set_text(
            f"Visible: {len(vis_apps)} items  |  Apps Footprint: {format_bytes(app_sum)}  |  {data_lbl}: {data_txt}  |  Scan: {scan_ms} ms"
        )

    def _on_cell_toggled(self, _cell: Optional[Gtk.CellRendererToggle], path_str: str) -> None:
        sort_iter = self.sort_model.get_iter_from_string(path_str)
        if not sort_iter:
            return
        key = self.sort_model.get_value(sort_iter, self.COL_KEY)
        if key in self.checked_keys:
            self.checked_keys.remove(key)
            new_val = False
        else:
            self.checked_keys.add(key)
            new_val = True

        filter_iter = self.sort_model.convert_iter_to_child_iter(sort_iter)
        store_iter = self.filter_model.convert_iter_to_child_iter(filter_iter)
        self.store.set_value(store_iter, self.COL_SELECTED, new_val)
        self._update_subtitle()
        self._update_selection_ui()

    def _toggle_highlighted_checks(self) -> None:
        highlighted = self._get_highlighted_apps()
        if not highlighted:
            return
        all_checked = all(a.key in self.checked_keys for a in highlighted)
        for a in highlighted:
            if all_checked:
                self.checked_keys.discard(a.key)
            else:
                self.checked_keys.add(a.key)
        self._sync_checked_to_store()
        self._update_subtitle()
        self._update_selection_ui()

    def _select_all_visible(self) -> None:
        treeiter = self.filter_model.get_iter_first()
        added = 0
        skipped_sys = 0
        while treeiter is not None:
            key = self.filter_model.get_value(treeiter, self.COL_KEY)
            app = self.apps_by_key.get(key)
            if app:
                if app.is_system:
                    skipped_sys += 1
                else:
                    self.checked_keys.add(key)
                    added += 1
            treeiter = self.filter_model.iter_next(treeiter)

        self._sync_checked_to_store()
        self._update_subtitle()
        self._update_selection_ui()
        if added == 0 and skipped_sys > 0:
            self.status_label.set_text("Only [system] packages are visible - check them individually if needed")

    def _clear_checked(self) -> None:
        self.checked_keys.clear()
        self._sync_checked_to_store()
        self._update_subtitle()
        self._update_selection_ui()

    def _sync_checked_to_store(self) -> None:
        treeiter = self.store.get_iter_first()
        while treeiter is not None:
            key = self.store.get_value(treeiter, self.COL_KEY)
            self.store.set_value(treeiter, self.COL_SELECTED, key in self.checked_keys)
            treeiter = self.store.iter_next(treeiter)

    def _get_highlighted_apps(self) -> List[AppEntry]:
        model, paths = self.tree.get_selection().get_selected_rows()
        out: List[AppEntry] = []
        for path in paths:
            key = model.get_value(model.get_iter(path), self.COL_KEY)
            app = self.apps_by_key.get(key)
            if app:
                out.append(app)
        return out

    def _get_selected_apps(self) -> List[AppEntry]:
        """Return checked apps if any checkboxes are ticked; otherwise highlighted rows."""
        if self.checked_keys:
            return [a for a in self.apps if a.key in self.checked_keys]
        return self._get_highlighted_apps()

    def _on_selection_changed(self, _sel: Gtk.TreeSelection) -> None:
        self._update_selection_ui()
        if self.show_inspector:
            self._update_inspector()

    def _update_selection_ui(self) -> None:
        checked = [a for a in self.apps if a.key in self.checked_keys]
        highlighted = self._get_highlighted_apps()
        targets = checked if checked else highlighted

        self.btn_clear_sel.set_sensitive(len(checked) > 0)
        self.delete_btn.set_sensitive(len(targets) > 0)

        has_caches = any(bool(a.cache_paths) for a in targets)
        self.sweep_cache_btn.set_sensitive(has_caches)

        if self.mode == self.MODE_CACHES:
            self.delete_btn.set_label(f"Sweep Caches ({len(targets)})..." if len(targets) > 1 else "Sweep Cache...")
        elif checked:
            self.delete_btn.set_label(f"Delete Selected ({len(checked)})...")
        elif len(highlighted) > 1:
            self.delete_btn.set_label(f"Delete Selected ({len(highlighted)})...")
        else:
            self.delete_btn.set_label("Delete App + Data...")

        can_open = (
            len(targets) == 1
            and any(os.path.exists(d.path) for d in (targets[0].data_paths or targets[0].app_files))
        )
        self.open_data_btn.set_sensitive(can_open)

        if not targets:
            self.status_label.set_text("Check multiple apps (or click/Space) to delete with their data")
            return

        if len(targets) == 1:
            a = targets[0]
            dsz = format_bytes(a.total_data_bytes) if a.data_paths else "0 B"
            prefix = "Checked" if checked else "Selected"
            self.status_label.set_text(
                f"{prefix}: {a.name} ({a.source_label}) · App: {format_bytes(a.app_size_bytes)} · Data: {dsz}"
            )
        else:
            app_total = sum(a.app_size_bytes for a in targets)
            known_data = [a.total_data_bytes for a in targets if a.total_data_bytes is not None]
            data_txt = format_bytes(sum(known_data)) if len(known_data) == len(targets) else "Calculating..."
            prefix = "Checked" if checked else "Highlighted"
            self.status_label.set_text(
                f"{prefix}: {len(targets)} apps · Apps: {format_bytes(app_total)} · Data: {data_txt}"
            )

    def _update_inspector(self) -> None:
        for child in self.inspector_box.get_children():
            self.inspector_box.remove(child)

        highlighted = self._get_highlighted_apps()
        targets = highlighted if highlighted else self._get_selected_apps()
        if not targets:
            empty = Gtk.Label(label="Select any application row to inspect its files, data folders, caches, and running status.")
            empty.set_line_wrap(True)
            empty.set_xalign(0.0)
            empty.get_style_context().add_class("dim-label")
            self.inspector_box.pack_start(empty, False, False, 0)
            self.inspector_box.show_all()
            return

        app = targets[0]
        top = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=10)
        pix = self.icon_resolver.get_pixbuf(app.icon_name, 40)
        if pix:
            top.pack_start(Gtk.Image.new_from_pixbuf(pix), False, False, 0)
        title_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=2)
        name_lbl = Gtk.Label()
        name_lbl.set_markup(f"<span size='large' weight='bold'>{GLib.markup_escape_text(app.name)}</span>")
        name_lbl.set_xalign(0.0)
        name_lbl.set_line_wrap(True)
        sub_lbl = Gtk.Label(label=f"{app.source_label} · {app.pkg_id}")
        sub_lbl.set_xalign(0.0)
        sub_lbl.set_line_wrap(True)
        sub_lbl.get_style_context().add_class("dim-label")
        title_box.pack_start(name_lbl, False, False, 0)
        title_box.pack_start(sub_lbl, False, False, 0)
        top.pack_start(title_box, True, True, 0)
        self.inspector_box.pack_start(top, False, False, 0)

        if app.summary:
            sum_lbl = Gtk.Label(label=app.summary)
            sum_lbl.set_xalign(0.0)
            sum_lbl.set_line_wrap(True)
            self.inspector_box.pack_start(sum_lbl, False, False, 0)

        # Size summary card
        sz_card = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=4)
        sz_card.get_style_context().add_class("inspector-card")
        dsz = app.total_data_bytes
        csz = app.total_cache_bytes
        total_fp = app.app_size_bytes + (dsz or 0)
        for k_txt, v_txt in (
            ("Application Size", format_bytes(app.app_size_bytes)),
            ("User Data Size", format_bytes(dsz)),
            ("Cache Size", format_bytes(csz)),
            ("Total Footprint", format_bytes(total_fp)),
        ):
            r = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
            kl = Gtk.Label(label=k_txt)
            kl.set_xalign(0.0)
            vl = Gtk.Label()
            vl.set_markup(f"<b>{GLib.markup_escape_text(v_txt)}</b>")
            vl.set_xalign(1.0)
            r.pack_start(kl, True, True, 0)
            r.pack_end(vl, False, False, 0)
            sz_card.pack_start(r, False, False, 0)
        self.inspector_box.pack_start(sz_card, False, False, 0)

        # Running process status
        pids = find_running_pids_for_apps([app])
        if pids:
            run_card = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
            run_card.get_style_context().add_class("inspector-card")
            rlbl = Gtk.Label()
            rlbl.set_markup(f"<b>Running:</b> {len(pids)} process(es)")
            rlbl.set_xalign(0.0)
            stop_btn = make_icon_button("Stop App", "process-stop-symbolic")
            stop_btn.connect("clicked", lambda *_: self._stop_running_app(app, pids))
            run_card.pack_start(rlbl, True, True, 0)
            run_card.pack_end(stop_btn, False, False, 0)
            self.inspector_box.pack_start(run_card, False, False, 0)

        # Quick single-app action buttons
        act_row = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=6)
        if app.data_paths and app.source != "leftover":
            wipe_btn = make_icon_button("Wipe Data Only", "edit-clear-symbolic", "Delete user data while keeping app installed")
            wipe_btn.connect("clicked", lambda *_: self._confirm_custom([app], data_only=True))
            act_row.pack_start(wipe_btn, True, True, 0)
        if app.cache_paths:
            sc_btn = make_icon_button("Sweep Cache", "edit-clear-all-symbolic", "Delete only caches for this app")
            sc_btn.connect("clicked", lambda *_: self._confirm_custom([app], cache_only=True))
            act_row.pack_start(sc_btn, True, True, 0)
        if act_row.get_children():
            self.inspector_box.pack_start(act_row, False, False, 0)

        # Detected paths list
        all_paths = list(app.app_files) + list(app.data_paths)
        if all_paths:
            phdr = Gtk.Label()
            phdr.set_markup(f"<b>Detected Paths ({len(all_paths)})</b>")
            phdr.set_xalign(0.0)
            self.inspector_box.pack_start(phdr, False, False, 2)

            for item in all_paths:
                pcard = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=6)
                pcard.get_style_context().add_class("inspector-card")
                ptxt = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=1)
                pl = Gtk.Label()
                pl.set_markup(f"<b>{GLib.markup_escape_text(format_home_path(item.path))}</b>")
                pl.set_xalign(0.0)
                pl.set_ellipsize(Pango.EllipsizeMode.MIDDLE)
                meta = Gtk.Label(label=f"{item.category} · {format_bytes(item.size_bytes)}")
                meta.set_xalign(0.0)
                meta.get_style_context().add_class("dim-label")
                ptxt.pack_start(pl, False, False, 0)
                ptxt.pack_start(meta, False, False, 0)
                pcard.pack_start(ptxt, True, True, 0)

                open_p = Gtk.Button.new_from_icon_name("folder-open-symbolic", Gtk.IconSize.BUTTON)
                open_p.set_tooltip_text("Open folder in file manager")
                open_p.connect("clicked", lambda _b, path=item.path: self._open_path(path))
                pcard.pack_end(open_p, False, False, 0)
                self.inspector_box.pack_start(pcard, False, False, 0)

        self.inspector_box.show_all()

    def _stop_running_app(self, app: AppEntry, pids: Sequence[Tuple[int, str]]) -> None:
        dlg = Gtk.MessageDialog(
            transient_for=self,
            modal=True,
            message_type=Gtk.MessageType.QUESTION,
            buttons=Gtk.ButtonsType.NONE,
            text=f'Stop running "{app.name}" processes?',
        )
        dlg.format_secondary_text(f"Send SIGTERM to {len(pids)} running process(es)?")
        cancel_b = dlg.add_button("Cancel", Gtk.ResponseType.CANCEL)
        stop_b = dlg.add_button("Stop (SIGTERM)", Gtk.ResponseType.ACCEPT)
        stop_b.get_style_context().add_class("destructive-action")
        dlg.set_default_response(Gtk.ResponseType.CANCEL)
        cancel_b.grab_focus()
        resp = dlg.run()
        dlg.destroy()
        if resp == Gtk.ResponseType.ACCEPT:
            for pid, _lbl in pids:
                if not self.dry_run:
                    try:
                        os.kill(pid, signal.SIGTERM)
                    except OSError:
                        pass
            GLib.timeout_add(400, lambda: (self._update_inspector(), False)[1])

    def _on_query_tooltip(
        self,
        tree: Gtk.TreeView,
        x: int,
        y: int,
        keyboard_mode: bool,
        tooltip: Gtk.Tooltip,
    ) -> bool:
        ok, _x, _y, model, path, _iter = tree.get_tooltip_context(x, y, keyboard_mode)
        if not ok:
            return False
        key = model.get_value(model.get_iter(path), self.COL_KEY)
        app = self.apps_by_key.get(key)
        if not app:
            return False
        lines = [
            f"{app.name} ({app.source_label})",
            f"ID / Package: {app.pkg_id}",
            f"App Size: {format_bytes(app.app_size_bytes)} | Data Size: {format_bytes(app.total_data_bytes)}",
        ]
        if app.summary:
            lines.append(app.summary)
        if app.data_paths:
            lines.append("Data paths:")
            for d in app.data_paths[:6]:
                lines.append(f"  - {format_home_path(d.path)} ({format_bytes(d.size_bytes)})")
            if len(app.data_paths) > 6:
                lines.append(f"  ...and {len(app.data_paths) - 6} more")
        tooltip.set_text("\n".join(lines))
        return True

    def _on_row_activated(self, _tree: Gtk.TreeView, path: Gtk.TreePath, _col: Gtk.TreeViewColumn) -> None:
        if self.checked_keys:
            row_iter = self.sort_model.get_iter(path)
            if row_iter:
                key = self.sort_model.get_value(row_iter, self.COL_KEY)
                if key not in self.checked_keys:
                    self._on_cell_toggled(None, path.to_string())
                    return
        self.confirm_and_delete_selected()

    def _open_path(self, path: str) -> None:
        target = path if os.path.isdir(path) else os.path.dirname(path)
        if os.path.isdir(target):
            subprocess.Popen(["xdg-open", target], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

    def _open_selected_data_folder(self) -> None:
        sel = self._get_selected_apps()
        if len(sel) != 1:
            return
        for d in (sel[0].data_paths or sel[0].app_files):
            if os.path.exists(d.path):
                self._open_path(d.path)
                return

    def _open_features_dialog(self) -> None:
        dlg = FeaturesDialog(self)
        dlg.run()
        dlg.destroy()

    def _open_tools_dialog(self) -> None:
        dlg = CleanToolsDialog(self)
        dlg.run()
        dlg.destroy()

    def trigger_feature_action(self, action: str) -> None:
        if action.startswith("mode:"):
            parts = action.split(":")
            m = parts[1]
            src = parts[2] if len(parts) > 2 else "all"
            if m == self.MODE_APPS:
                self.btn_mode_apps.set_active(True)
            elif m == self.MODE_ALL_APT:
                self.btn_mode_all_apt.set_active(True)
            elif m == self.MODE_CACHES:
                self.btn_mode_caches.set_active(True)
            elif m == self.MODE_LEFTOVER:
                self.btn_mode_leftover.set_active(True)
            if src != "all" and self.source_combo.get_sensitive():
                self.source_combo.set_active_id(src)
        elif action == "action:select_all":
            self._select_all_visible()
        elif action == "action:toggle_system":
            self.hide_sys_btn.set_active(not self.hide_sys_btn.get_active())
        elif action == "action:toggle_dry":
            self.dry_btn.set_active(not self.dry_btn.get_active())
        elif action == "action:toggle_theme":
            self._apply_theme("dark" if self.theme_mode == "light" else "light", persist=True)
        elif action == "action:toggle_inspector":
            self.inspector_btn.set_active(not self.inspector_btn.get_active())
        elif action == "action:refresh":
            self.refresh_apps()
        elif action == "tool:flatpak_unused":
            self._clean_unused_flatpak_runtimes()
        elif action == "tool:apt_clean":
            self._clean_apt_maintenance()
        elif action == "tool:export":
            self._export_report()

    def _clean_unused_flatpak_runtimes(self) -> None:
        if not shutil.which("flatpak"):
            self._show_info("Flatpak Not Found", "Flatpak is not installed on this system.")
            return
        dlg = Gtk.MessageDialog(
            transient_for=self,
            modal=True,
            message_type=Gtk.MessageType.QUESTION,
            buttons=Gtk.ButtonsType.NONE,
            text="Remove unused Flatpak runtimes and extensions?",
        )
        note = "Runs: flatpak uninstall --unused -y --noninteractive"
        if self.dry_run:
            note = "[DRY RUN] Would simulate: flatpak uninstall --unused -y --noninteractive"
        dlg.format_secondary_text(note)
        cancel_b = dlg.add_button("Cancel", Gtk.ResponseType.CANCEL)
        ok_b = dlg.add_button("Run Cleanup", Gtk.ResponseType.ACCEPT)
        if not self.dry_run:
            ok_b.get_style_context().add_class("destructive-action")
        dlg.set_default_response(Gtk.ResponseType.CANCEL)
        cancel_b.grab_focus()
        resp = dlg.run()
        dlg.destroy()
        if resp != Gtk.ResponseType.ACCEPT:
            return

        prog = ProgressDialog(self, "Cleaning Unused Flatpak Runtimes...")

        def worker() -> None:
            for inst in ("--system", "--user"):
                cmd = ["flatpak", "uninstall", "--unused", "-y", "--noninteractive", inst]
                if self.dry_run:
                    GLib.idle_add(prog.log, f"[DRY RUN] $ {' '.join(cmd)}")
                else:
                    GLib.idle_add(prog.log, f"$ {' '.join(cmd)}")
                    p = subprocess.run(cmd, capture_output=True, text=True)
                    if p.stdout.strip():
                        GLib.idle_add(prog.log, p.stdout.strip())
                    if p.stderr.strip():
                        GLib.idle_add(prog.log, p.stderr.strip())
            GLib.idle_add(self._on_execution_finished, prog, "Flatpak unused runtime check complete.")

        threading.Thread(target=worker, daemon=True).start()
        prog.run()
        prog.destroy()

    def _clean_apt_maintenance(self) -> None:
        if not shutil.which("apt-get"):
            self._show_info("APT Not Found", "apt-get is not installed on this system.")
            return
        dlg = Gtk.MessageDialog(
            transient_for=self,
            modal=True,
            message_type=Gtk.MessageType.QUESTION,
            buttons=Gtk.ButtonsType.NONE,
            text="Purge unused APT dependencies and clean APT cache?",
        )
        note = "Runs via pkexec: apt-get autoremove --purge -y && apt-get clean"
        if self.dry_run:
            note = "[DRY RUN] Would simulate: apt-get autoremove --purge -y && apt-get clean"
        dlg.format_secondary_text(note)
        cancel_b = dlg.add_button("Cancel", Gtk.ResponseType.CANCEL)
        ok_b = dlg.add_button("Run APT Clean", Gtk.ResponseType.ACCEPT)
        if not self.dry_run:
            ok_b.get_style_context().add_class("destructive-action")
        dlg.set_default_response(Gtk.ResponseType.CANCEL)
        cancel_b.grab_focus()
        resp = dlg.run()
        dlg.destroy()
        if resp != Gtk.ResponseType.ACCEPT:
            return

        prog = ProgressDialog(self, "APT Maintenance Cleanup...")

        def worker() -> None:
            if self.dry_run:
                GLib.idle_add(prog.log, "[DRY RUN] (pkexec) # DEBIAN_FRONTEND=noninteractive apt-get autoremove --purge -y")
                GLib.idle_add(prog.log, "[DRY RUN] (pkexec) # apt-get clean")
                GLib.idle_add(self._on_execution_finished, prog, "Dry-run APT maintenance complete.")
                return
            script_path = None
            try:
                with tempfile.NamedTemporaryFile("w", suffix=".sh", delete=False) as tf:
                    tf.write("#!/usr/bin/env bash\nset -e\nDEBIAN_FRONTEND=noninteractive apt-get autoremove --purge -y\napt-get clean\n")
                    script_path = tf.name
                os.chmod(script_path, 0o644)
                proc = subprocess.Popen(["pkexec", "/bin/bash", script_path], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
                assert proc.stdout is not None
                for ln in proc.stdout:
                    GLib.idle_add(prog.log, ln.rstrip("\n"))
                rc = proc.wait()
                msg = "APT cleanup complete." if rc == 0 else f"APT cleanup exited with code {rc}."
            except Exception as exc:
                msg = f"APT cleanup failed: {exc}"
            finally:
                if script_path and os.path.exists(script_path):
                    try:
                        os.unlink(script_path)
                    except OSError:
                        pass
            GLib.idle_add(self._on_execution_finished, prog, msg)

        threading.Thread(target=worker, daemon=True).start()
        prog.run()
        prog.destroy()

    def _export_report(self) -> None:
        chooser = Gtk.FileChooserDialog(
            title="Export App & Disk Audit Report",
            parent=self,
            action=Gtk.FileChooserAction.SAVE,
        )
        chooser.add_button("Cancel", Gtk.ResponseType.CANCEL)
        chooser.add_button("Save Report", Gtk.ResponseType.ACCEPT)
        chooser.set_do_overwrite_confirmation(True)
        chooser.set_current_name("linux-app-deleter-report.json")

        for label, pat in (("JSON Report (*.json)", "*.json"), ("CSV Table (*.csv)", "*.csv"), ("Markdown Summary (*.md)", "*.md")):
            flt = Gtk.FileFilter()
            flt.set_name(label)
            flt.add_pattern(pat)
            chooser.add_filter(flt)

        resp = chooser.run()
        filename = chooser.get_filename() if resp == Gtk.ResponseType.ACCEPT else None
        chooser.destroy()
        if not filename:
            return

        rows = []
        for a in self.apps:
            rows.append({
                "name": a.name,
                "pkg_id": a.pkg_id,
                "source": a.source_label,
                "is_system": a.is_system,
                "app_size_bytes": a.app_size_bytes,
                "data_size_bytes": a.total_data_bytes or 0,
                "cache_size_bytes": a.total_cache_bytes or 0,
                "data_paths": [format_home_path(d.path) for d in a.data_paths],
            })

        try:
            low = filename.lower()
            if low.endswith(".csv"):
                with open(filename, "w", newline="", encoding="utf-8") as fh:
                    w = csv.writer(fh)
                    w.writerow(["Name", "Package ID", "Source", "System", "App Bytes", "Data Bytes", "Cache Bytes", "Data Paths"])
                    for r in rows:
                        w.writerow([r["name"], r["pkg_id"], r["source"], r["is_system"], r["app_size_bytes"], r["data_size_bytes"], r["cache_size_bytes"], "; ".join(r["data_paths"])])
            elif low.endswith(".md"):
                with open(filename, "w", encoding="utf-8") as fh:
                    fh.write("# Linux App & Data Deleter Audit Report\n\n")
                    fh.write("| Application | Source | App Size | Data Size | Paths |\n")
                    fh.write("| :--- | :--- | ---: | ---: | :--- |\n")
                    for r in rows:
                        fh.write(f"| {r['name']} | {r['source']} | {format_bytes(r['app_size_bytes'])} | {format_bytes(r['data_size_bytes'])} | {', '.join(r['data_paths'])} |\n")
            else:
                with open(filename, "w", encoding="utf-8") as fh:
                    json.dump(rows, fh, indent=2)
            self._show_info("Export Complete", f"Saved {len(rows)} entries to:\n{filename}")
        except OSError as exc:
            self._show_info("Export Failed", str(exc))

    def _show_info(self, title: str, message: str) -> None:
        dlg = Gtk.MessageDialog(
            transient_for=self,
            modal=True,
            message_type=Gtk.MessageType.INFO,
            buttons=Gtk.ButtonsType.OK,
            text=title,
        )
        dlg.format_secondary_text(message)
        dlg.run()
        dlg.destroy()

    def confirm_and_sweep_caches(self) -> None:
        selected = self._get_selected_apps()
        if selected:
            self._confirm_custom(selected, cache_only=True)

    def confirm_and_delete_selected(self) -> None:
        selected = self._get_selected_apps()
        if not selected:
            return
        if self.mode == self.MODE_CACHES:
            self._confirm_custom(selected, cache_only=True)
        else:
            self._confirm_custom(selected, cache_only=False, data_only=False)

    def _confirm_custom(self, selected: Sequence[AppEntry], cache_only: bool = False, data_only: bool = False) -> None:
        running_pids = [] if cache_only else find_running_pids_for_apps(selected)
        dialog = ConfirmDeleteDialog(self, selected, running_pids, self.dry_run, cache_only=cache_only, data_only=data_only)
        resp = dialog.run()
        plan = dialog.get_plan() if resp == Gtk.ResponseType.ACCEPT else None
        dialog.destroy()
        if plan:
            self._execute_plan(plan, running_pids)

    def _execute_plan(self, plan: Dict[str, object], running_pids: Sequence[Tuple[int, str]]) -> None:
        uninstall_apps: List[AppEntry] = plan["uninstall_apps"]  # type: ignore[assignment]
        delete_items: List[Tuple[AppEntry, DataPathItem]] = plan["delete_items"]  # type: ignore[assignment]
        use_trash: bool = bool(plan["use_trash"])
        autoremove: bool = bool(plan["autoremove"])
        stop_running: bool = bool(plan["stop_running"])

        prog = ProgressDialog(
            self,
            "Dry Run Simulation" if self.dry_run else "Executing Cleanup...",
        )

        def ui_log(msg: str) -> None:
            GLib.idle_add(prog.log, msg)

        def ui_status(msg: str, frac: Optional[float] = None) -> None:
            GLib.idle_add(prog.set_status, msg, frac)

        def run_worker() -> None:
            errors: List[str] = []

            if stop_running and running_pids:
                ui_status("Closing running processes...", 0.1)
                for pid, label in running_pids:
                    if self.dry_run:
                        ui_log(f"[DRY RUN] Would send SIGTERM to {label} (PID {pid})")
                    else:
                        try:
                            os.kill(pid, signal.SIGTERM)
                            ui_log(f"Sent SIGTERM to {label} (PID {pid})")
                        except ProcessLookupError:
                            pass
                        except OSError as exc:
                            ui_log(f"Warning: could not stop PID {pid}: {exc.strerror}")
                if not self.dry_run:
                    time.sleep(0.8)

            selected_paths_by_app: Dict[str, Set[str]] = {}
            for app, item in delete_items:
                selected_paths_by_app.setdefault(app.key, set()).add(item.path)

            flatpaks = [a for a in uninstall_apps if a.source == "flatpak"]
            for app in flatpaks:
                ui_status(f"Uninstalling Flatpak: {app.name}...", 0.25)
                if not VALID_FLATPAK_ID_RE.match(app.pkg_id):
                    errors.append(f"Skipped invalid Flatpak ID: {app.pkg_id}")
                    continue

                sandbox_dir = os.path.abspath(os.path.join(HOME, ".var", "app", app.pkg_id))
                wants_sandbox_del = sandbox_dir in selected_paths_by_app.get(app.key, set())
                cmd = ["flatpak", "uninstall", "-y", "--noninteractive", f"--{app.installation}"]
                if wants_sandbox_del and not use_trash:
                    cmd.append("--delete-data")
                cmd.append(app.pkg_id)

                if self.dry_run:
                    ui_log(f"[DRY RUN] $ {' '.join(cmd)}")
                else:
                    ui_log(f"$ {' '.join(cmd)}")
                    proc = subprocess.run(cmd, capture_output=True, text=True)
                    if proc.stdout.strip():
                        ui_log(proc.stdout.strip())
                    if proc.returncode != 0:
                        err = proc.stderr.strip() or f"Exited with code {proc.returncode}"
                        ui_log(f"ERROR: {err}")
                        errors.append(f"Flatpak {app.name}: {err}")

            priv_cmds: List[str] = []
            snaps = [a for a in uninstall_apps if a.source == "snap"]
            for app in snaps:
                if not VALID_SNAP_NAME_RE.match(app.pkg_id):
                    errors.append(f"Skipped invalid Snap name: {app.pkg_id}")
                    continue
                snap_data_dir = os.path.abspath(os.path.join(HOME, "snap", app.pkg_id))
                wants_snap_data = snap_data_dir in selected_paths_by_app.get(app.key, set())
                purge_flag = "--purge " if (wants_snap_data or not os.path.lexists(snap_data_dir)) else ""
                priv_cmds.append(f"snap remove {purge_flag}--terminate {shlex.quote(app.pkg_id)}")

            apt_pkgs = [a.pkg_id for a in uninstall_apps if a.source == "apt"]
            valid_apt_pkgs = [p for p in apt_pkgs if VALID_APT_NAME_RE.match(p)]
            if len(valid_apt_pkgs) != len(apt_pkgs):
                errors.append("Skipped an invalid APT package identifier.")
            if valid_apt_pkgs:
                quoted_pkgs = " ".join(shlex.quote(p) for p in valid_apt_pkgs)
                priv_cmds.append(f"DEBIAN_FRONTEND=noninteractive apt-get purge -y {quoted_pkgs}")
                if autoremove:
                    priv_cmds.append("DEBIAN_FRONTEND=noninteractive apt-get autoremove --purge -y")

            if use_trash:
                for app, item in delete_items:
                    if app.source == "snap" and item.category == "Snap Data":
                        _delete_user_path(item.path, use_trash=True, dry_run=self.dry_run, log_fn=ui_log, errors=errors)

            if priv_cmds:
                ui_status("Running privileged package removal (authentication may be requested)...", 0.5)
                if self.dry_run:
                    for c in priv_cmds:
                        ui_log(f"[DRY RUN] (pkexec) # {c}")
                else:
                    script_path = None
                    try:
                        with tempfile.NamedTemporaryFile("w", suffix=".sh", delete=False) as tf:
                            tf.write("#!/usr/bin/env bash\nset -e\n")
                            for c in priv_cmds:
                                tf.write(f"echo '+ {c}'\n{c}\n")
                            script_path = tf.name
                        os.chmod(script_path, 0o644)
                        ui_log("Executing privileged operations via pkexec...")
                        proc = subprocess.Popen(
                            ["pkexec", "/bin/bash", script_path],
                            stdout=subprocess.PIPE,
                            stderr=subprocess.STDOUT,
                            text=True,
                        )
                        assert proc.stdout is not None
                        for line in proc.stdout:
                            ui_log(line.rstrip("\n"))
                        rc = proc.wait()
                        if rc != 0:
                            errors.append(f"Privileged removal failed (exit code {rc}).")
                    except Exception as exc:
                        errors.append(f"pkexec execution failed: {exc}")
                    finally:
                        if script_path and os.path.exists(script_path):
                            try:
                                os.unlink(script_path)
                            except OSError:
                                pass

            deleted_any_desktop = False
            for app in [a for a in uninstall_apps if a.source == "appimage"]:
                ui_status(f"Removing {app.name} files...", 0.75)
                for fitem in app.app_files:
                    if fitem.category in ("Launcher", "Broken Launcher"):
                        deleted_any_desktop = True
                    _delete_user_path(fitem.path, use_trash=use_trash, dry_run=self.dry_run, log_fn=ui_log, errors=errors)

            ui_status("Removing user data, configuration & files...", 0.85)
            for app, item in delete_items:
                if app.source == "snap" and item.category == "Snap Data" and use_trash:
                    continue
                if app.source == "flatpak" and item.category == "Sandbox Data" and not use_trash and app in flatpaks:
                    if not self.dry_run and not os.path.lexists(item.path):
                        ui_log(f"Removed by Flatpak: {format_home_path(item.path)}")
                        continue
                if item.category in ("Launcher", "Broken Launcher"):
                    deleted_any_desktop = True
                _delete_user_path(item.path, use_trash=use_trash, dry_run=self.dry_run, log_fn=ui_log, errors=errors)

            if deleted_any_desktop and not self.dry_run and shutil.which("update-desktop-database"):
                local_apps = os.path.join(HOME, ".local", "share", "applications")
                if os.path.isdir(local_apps):
                    subprocess.run(["update-desktop-database", local_apps], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

            if self.dry_run:
                summary = "Dry-run complete - no files or packages were modified."
            elif errors:
                summary = f"Finished with {len(errors)} error(s). Review the log above."
            else:
                summary = "Cleanup completed successfully."

            GLib.idle_add(self._on_execution_finished, prog, summary)

        threading.Thread(target=run_worker, daemon=True).start()
        prog.run()
        prog.destroy()

    def _on_execution_finished(self, prog: ProgressDialog, summary: str) -> bool:
        prog.finish(summary)
        if not self.dry_run:
            self.refresh_apps()
        return False


def _delete_user_path(
    path: str,
    use_trash: bool,
    dry_run: bool,
    log_fn: Callable[[str], None],
    errors: List[str],
) -> None:
    pretty = format_home_path(path)
    if not is_safe_user_delete_path(path):
        msg = f"Refused unsafe path: {pretty}"
        log_fn(f"ERROR: {msg}")
        errors.append(msg)
        return
    if not os.path.lexists(path):
        return

    if dry_run:
        action = "Move to Trash" if use_trash else "Delete"
        log_fn(f"[DRY RUN] {action}: {pretty}")
        return

    if use_trash and shutil.which("gio"):
        proc = subprocess.run(["gio", "trash", "--", path], capture_output=True, text=True)
        if proc.returncode == 0:
            log_fn(f"Moved to Trash: {pretty}")
            return
        err = proc.stderr.strip() or f"gio trash exit {proc.returncode}"
        log_fn(f"ERROR trashing {pretty}: {err}")
        errors.append(f"Trash {pretty}: {err}")
        return

    try:
        if os.path.islink(path) or not os.path.isdir(path):
            os.unlink(path)
        else:
            shutil.rmtree(path)
        log_fn(f"Deleted: {pretty}")
    except OSError as exc:
        msg = f"Failed to delete {pretty}: {exc.strerror or exc}"
        log_fn(f"ERROR: {msg}")
        errors.append(msg)


def main() -> None:
    GLib.set_prgname("delete-app")
    GLib.set_application_name("App & Data Deleter")
    start_all = os.environ.get("APP_DELETER_START_ALL") == "1"
    dry_run = os.environ.get("APP_DELETER_DRY_RUN") == "1"
    theme_override = os.environ.get("APP_DELETER_THEME", "")
    win = AppDeleterWindow(start_all=start_all, dry_run=dry_run, theme_override=theme_override)
    win.connect("destroy", Gtk.main_quit)
    win.show_all()
    Gtk.main()


if __name__ == "__main__":
    main()
PYEOF
fi

run_zenity_fallback
