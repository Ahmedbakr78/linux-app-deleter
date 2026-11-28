# Architecture Deep Dive

This document details the internal architecture of [`delete-app.sh`](../delete-app.sh), covering launcher dispatch, its 5-engine discovery pipeline, home-data correlation, asynchronous disk-size scanning, GTK 3 model chain, confirmation workflow, privilege batching, and Zenity checklist fallback.

---

## 1. High-Level Runtime Architecture

`delete-app.sh` is packaged as a single self-contained Bash script with three components:

1. **CLI & Environment Gate**: Parses `--all`, `--zenity`, `--dry-run`, and `-h`/`--help`, then checks that either `DISPLAY` or `WAYLAND_DISPLAY` is set.
2. **Primary GTK 3 Application**: Replaces the outer shell process via `exec python3 - "$@" <<'PYEOF' ... PYEOF` when `python3` and `gi` (`Gtk 3.0`) are installed and `--zenity` is not requested.
3. **Zenity 4 Fallback (`run_zenity_fallback`)**: Pure Bash + `zenity --list --checklist` workflow when GTK 3 bindings are unavailable or `--zenity` is passed.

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
        +str installation
        +bool is_desktop_app
        +bool is_system
        +bool is_manual_apt
        +tuple~str~ match_tokens
        +tuple~str~ wm_classes
        +tuple~str~ exec_names
        +total_data_bytes() int?
    }

    class IconResolver {
        +Gtk.IconTheme theme
        +dict by_id
        +dict by_exec
        -dict _cache
        +resolve_icon_name(candidates, fallback) str
        +get_pixbuf(icon_name, size) GdkPixbuf?
    }

    class ConfirmDeleteDialog {
        +list~AppEntry~ selected_apps
        +bool dry_run
        +dict app_checks
        +list data_checks
        +Gtk.CheckButton chk_trash
        +Gtk.CheckButton? chk_autoremove
        +Gtk.CheckButton? chk_stop_running
        +get_plan() dict
    }

    class ProgressDialog {
        +Gtk.Label status_lbl
        +Gtk.ProgressBar progress
        +Gtk.TextBuffer buffer
        +log(text)
        +set_status(text, frac)
        +finish(summary_text)
    }

    class AppDeleterWindow {
        +str mode
        +str source_filter
        +list~AppEntry~ apps
        +dict apps_by_key
        +set checked_keys
        +dict size_cache
        +refresh_apps()
        +confirm_and_delete_selected()
        -_execute_plan(plan, running_pids)
        -_start_background_size_scan(gen)
    }

    AppEntry *-- DataPathItem : app_files & data_paths
    AppDeleterWindow --> IconResolver : resolves app icons
    AppDeleterWindow --> AppEntry : manages in apps_by_key
    AppDeleterWindow ..> ConfirmDeleteDialog : creates modal prompt
    AppDeleterWindow ..> ProgressDialog : streams async execution
```

---

## 2. Discovery & Correlation Engine Flow

### Fast Batch Discovery (`discover_apps`)

Instead of calling `dpkg -S` or `apt-cache` hundreds of times per package, `discover_apps()` batches system queries to keep startup under ~1 second:
- **Flatpak**: Single `flatpak list --app --columns=name,application,origin,installation,size` call (normalizing non-breaking spaces `\xa0` in sizes before parsing).
- **Snap**: Single `snap list --color=never` call combined with direct `os.path.getsize()` over `/var/lib/snapd/snaps/<name>_*.snap` and `.desktop` parsing from `/var/lib/snapd/desktop/applications/`.
- **APT / `.deb`**:
  1. Single `apt-mark showmanual` call.
  2. Batched `dpkg -S` across `/usr/share/applications/*.desktop` and `/usr/local/share/applications/*.desktop` (chunked at 300 files per call).
  3. Single `dpkg-query -W` retrieving `Package`, `Installed-Size`, `Essential`, `Priority`, `Status`, and `binary:Summary` for all installed packages.
- **AppImage & Local Apps**: Parses `~/.local/share/applications/*.desktop` (ignoring `flatpak`/`snap`/`gapplication`/`xdg-open` wrappers and scripts in personal user directories like `~/Music` or `~/Documents`), then walks `~/AppImages`, `~/Applications`, and `~/.local/bin` up to depth 2.
- **Leftover Data**: Compares `~/.var/app/*` against installed Flatpak IDs, `~/snap/*` against installed Snap names, and flags broken local `.desktop` entries whose `TryExec`/`Exec` target no longer exists.

```mermaid
flowchart TD
    Start["discover_apps(icon_resolver)"] --> Collect["Collect Flatpak, Snap, APT, and Local/AppImage AppEntry objects"]
    Collect --> ScanHome["scan_home_data_dirs() builds O(1) lowercase lookup index"]
    ScanHome --> ClaimNative["Collect match_tokens from native APT/Snap/AppImage apps"]
    ClaimNative --> Attach["attach_user_data_paths(apps, home_index)"]
    Attach --> Leftover["Scan ~/.var/app, ~/snap, and broken_launchers for Leftover entries"]
    Leftover --> Done["Return unified List[AppEntry]"]
```

---

## 3. Asynchronous Disk-Size Scanning

User data folders (for example AI/IDE sandboxes or browser caches) can contain tens of thousands of files and multiple gigabytes. To keep the window responsive immediately on launch:

1. `refresh_apps()` populates `Gtk.ListStore` right away using package-reported app sizes and `"..."` for unmeasured user data directories.
2. `_start_background_size_scan(gen)` spawns a daemon thread tied to a monotonic generation counter (`self._scan_gen`).
3. For each `DataPathItem` whose `size_bytes` is `None`, the worker computes size via iterative `os.scandir()` (`compute_path_size`, without following symlinks) and caches results in `self.size_cache`.
4. Updates are marshaled onto the GTK main loop via `GLib.idle_add(self._apply_data_size_update, gen, app.key, total)`. If the user triggers a new refresh or closes the window (`gen != self._scan_gen` or `self._closing`), stale workers exit cleanly.

---

## 4. GTK 3 Model Chain & Multi-Selector Mechanics

```mermaid
flowchart LR
    Store["Gtk.ListStore (11 columns: key, selected, pixbuf, markup, sort_name, source, app_sz_str, app_sz_val, data_sz_str, data_sz_val, preview)"]
    Filter["Gtk.TreeModelFilter (_filter_visible_func checks mode, source_filter, and search query)"]
    Sort["Gtk.TreeModelSort (numeric sorting on app_sz_val and data_sz_val; toggle sort on COL_SELECTED)"]
    Tree["Gtk.TreeView (CellRendererToggle + Pixbuf + Text + Tooltip)"]

    Store --> Filter --> Sort --> Tree
```

### Key Multi-Selector Design Details
- **`checked_keys: Set[str]`** acts as the source of truth so selections persist across search queries, source filtering, and column sorting.
- Clicking a `Gtk.CellRendererToggle` passes a `Gtk.TreeModelSort` path string to `_on_cell_toggled()`, which converts `sort_iter -> filter_iter -> store_iter` to update `COL_SELECTED`.
- `_select_all_visible()` reads visible keys from `self.filter_model` and skips entries where `app.is_system == True`.
- `_get_selected_apps()` returns all checked apps when `self.checked_keys` is non-empty, and seamlessly falls back to highlighted `Gtk.TreeSelection` row(s) when no checkboxes are ticked.

---

## 5. Privilege Separation & Execution Worker

When the user confirms `ConfirmDeleteDialog`, `_execute_plan()` spawns a background worker thread driving `ProgressDialog`:

1. **Optional Graceful Stop (`SIGTERM`)**: If active processes matching selected apps were found by `find_running_pids_for_apps()` and the user kept the stop checkbox checked, sends `os.kill(pid, signal.SIGTERM)` and waits `0.8s`.
2. **Flatpak Uninstall**: Executes `flatpak uninstall -y --noninteractive --<system|user> [--delete-data] <app_id>` per selected Flatpak. Omitting `--delete-data` when **Move to Trash** is enabled (or when `~/.var/app/<id>` is unchecked) preserves exact user intent.
3. **Snap Data Trash-Before-Remove**: When **Move to Trash** is enabled for a Snap, `~/snap/<pkg>` is moved to Trash via `gio trash` **before** `snap remove` runs.
4. **Single Batched `pkexec` Script**: Validated Snap and APT commands (`VALID_SNAP_NAME_RE`, `VALID_APT_NAME_RE`) are written to a temporary `.sh` script (`chmod 0644`) and executed in **one** `pkexec /bin/bash <script>` invocation, streaming stdout/stderr line-by-line into `ProgressDialog`. The temp file is always unlinked in `finally`.
5. **Unprivileged User Cleanup**: AppImage files, dedicated `~/Applications/<App>` bundles, `.desktop` launchers, sidecar icons, and checked user data folders are deleted or trashed strictly under the normal user's UID via `_delete_user_path()` + `is_safe_user_delete_path()`.
6. **Desktop Database Refresh**: Calls `update-desktop-database ~/.local/share/applications` whenever any `.desktop` file was removed.
