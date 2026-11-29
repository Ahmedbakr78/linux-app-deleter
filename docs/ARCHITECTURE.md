# Architecture Deep Dive

This document details the internal architecture of [`delete-app.sh`](../delete-app.sh) (v2.0.0), covering launcher dispatch, parallel discovery across 5 engines, cache & home-data correlation, 4-worker async sizing, Light & Dark theming, collapsible Inspector pane, GTK 3 model chain, privilege batching, and Zenity checklist fallback.

---

## 1. High-Level Runtime Architecture

`delete-app.sh` is packaged as a single self-contained Bash script with three components:

1. **CLI & Environment Gate**: Parses `--all`, `--light`, `--dark`, `--zenity`, `--dry-run`, and `-h`/`--help`, then verifies `DISPLAY` or `WAYLAND_DISPLAY`.
2. **Primary GTK 3 Application**: Replaces the outer shell process via `exec python3 - "$@" <<'PYEOF' ... PYEOF` when `python3` and `gi` (`Gtk 3.0`) are available and `--zenity` is not passed.
3. **Zenity 4 Fallback (`run_zenity_fallback`)**: Pure Bash + `zenity --list --checklist` workflow when GTK 3 bindings are absent or `--zenity` is requested.

```mermaid
classDiagram
    class DataPathItem {
        +str path
        +str category
        +bool is_primary
        +str note
        +int? size_bytes
    }

    class AppEntry {
        +str key
        +str name
        +str pkg_id
        +str source
        +str source_label
        +str summary
        +str icon_name
        +int app_size_bytes
        +list~DataPathItem~ app_files
        +list~DataPathItem~ data_paths
        +list~DataPathItem~ cache_paths
        +str search_blob
        +total_data_bytes() int?
        +total_cache_bytes() int?
    }

    class AppDeleterWindow {
        +str theme_mode
        +str mode
        +bool dry_run
        +bool hide_system
        +bool show_inspector
        +list~AppEntry~ apps
        +set checked_keys
        +dict size_cache
        +refresh_apps()
        +trigger_feature_action(action)
        +confirm_and_delete_selected()
        +confirm_and_sweep_caches()
    }

    class ConfirmDeleteDialog {
        +bool cache_only
        +bool data_only
        +dict app_checks
        +list data_checks
        +get_plan() dict
    }

    class FeaturesDialog {
        +search
        +render_rows()
    }

    class CleanToolsDialog {
        +open_caches()
        +clean_flatpak_unused()
        +clean_apt()
        +export_report()
    }

    AppEntry *-- DataPathItem : app_files, data_paths, cache_paths
    AppDeleterWindow --> AppEntry : stores in apps_by_key
    AppDeleterWindow ..> ConfirmDeleteDialog : modal confirmation
    AppDeleterWindow ..> FeaturesDialog : 24-feature hub
    AppDeleterWindow ..> CleanToolsDialog : maintenance tools
```

---

## 2. Parallel Discovery & 4-Worker Disk Sizing

Instead of blocking sequentially on each package manager, `discover_apps()` launches five raw collection tasks simultaneously inside `concurrent.futures.ThreadPoolExecutor(max_workers=5)`:
1. `_fetch_flatpak_raw()` (`flatpak list --app`)
2. `_fetch_snap_raw()` (`snap list` + `/var/lib/snapd/snaps` sizes)
3. `_fetch_apt_raw()` (`apt-mark showmanual` + chunked `dpkg -S` + single `dpkg-query -W`)
4. `_fetch_local_raw()` (`~/.local/share/applications/*.desktop` + `~/AppImages`, `~/Applications`, `~/.local/bin`)
5. `scan_home_data_dirs()` (`~/.config`, `~/.local/share`, `~/.cache`, `~/.local/state`)

Once results return, GTK icons are resolved safely on the main thread, `AppEntry.search_blob` is precomputed for instant live search, and `_start_background_size_scan(gen)` computes deep directory sizes across **4 worker threads** (`ThreadPoolExecutor(max_workers=4)`) with batched `GLib.idle_add` updates (`_apply_batch_size_updates`).

---

## 3. Light (White) Mode & Dark Mode Engine

- Theme selection (`light` or `dark`) is persisted in `~/.config/linux-app-deleter/settings.json` and can be overridden with `--light` or `--dark`.
- `_apply_theme()` configures `Gtk.Settings.gtk-application-prefer-dark-theme`, swaps `LIGHT_THEME_CSS` vs `DARK_THEME_CSS` at `STYLE_PROVIDER_PRIORITY_USER`, updates HeaderBar toggle state, and re-renders row Pango markup (`_format_row_markup`) and the Inspector panel so contrast stays crisp in both modes.

---

## 4. Privilege Separation & Execution Worker

1. **Optional Graceful Stop (`SIGTERM`)** for running user processes matching selected apps.
2. **Flatpak Uninstall**: Runs `flatpak uninstall -y --noninteractive --<system|user> [--delete-data] <app_id>`.
3. **Snap Trash-Before-Remove**: When **Move to Trash** is enabled, trashes `~/snap/<pkg>` before running `snap remove --purge`.
4. **Single Batched `pkexec` Script**: Regex-validated Snap and APT commands (`VALID_SNAP_NAME_RE`, `VALID_APT_NAME_RE`) run in one `pkexec /bin/bash <temp_script>` prompt. Root **never** handles `$HOME` paths.
5. **Unprivileged User Cleanup**: Removes or trashes AppImage files, dedicated bundles, `.desktop` launchers, data folders, or cache-only folders strictly as the current UID, guarded by `is_safe_user_delete_path()`.
