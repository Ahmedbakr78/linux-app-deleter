# Usage & Multi-Selector Guide

This guide covers every workflow in **Linux App & Data Deleter** ([`delete-app.sh`](../delete-app.sh)).

---

## 1. Launching the Tool

```bash
# Launch GTK 3 GUI in default "Apps" view
./delete-app.sh

# Simulate deletions safely without modifying anything
./delete-app.sh --dry-run

# Start in "All APT" view (includes manual CLI/system packages)
./delete-app.sh --all

# Force the lightweight Zenity checklist interface
./delete-app.sh --zenity

# Combine flags (Zenity + Dry Run)
./delete-app.sh --zenity --dry-run
```

If you installed via `./install.sh`, launch **App & Data Deleter** from your desktop application menu or run `delete-app` from your terminal.

---

## 2. View Modes & Filters

Use the segmented control at the top-left of the header bar:

1. **Apps** *(default)* — Lists desktop applications across **Flatpak**, **Snap**, **APT**, and **AppImage / Local Apps**.
2. **All APT** — Lists all manually installed APT packages (`apt-mark showmanual`) plus APT desktop apps. Core OS packages are badged `[system]`.
3. **Leftover Data** — Lists orphaned `~/.var/app/*` directories (uninstalled Flatpaks), `~/snap/*` directories (uninstalled Snaps), and broken `.desktop` launchers in `~/.local/share/applications/`.

### Search & Source Filter
- Type in the search bar (`Ctrl+F`) to filter live across app name, package ID, summary, source label, and discovered data paths.
- Use the **Source** dropdown (`All Sources`, `Flatpak`, `Snap`, `APT (.deb)`, `AppImage / Local`) to narrow the list to one package ecosystem.

---

## 3. Selecting Multiple Apps (Multi-Selector)

```mermaid
flowchart LR
    Browse["Browse or Filter Apps"] --> Method{"Choose Selection Method"}
    Method -- "Click ✓ checkboxes" --> Checked["Checked queue (persists across filters/sorts)"]
    Method -- "Search + Select All / Ctrl+A" --> Checked
    Method -- "Highlight rows + Space" --> Checked
    Method -- "Single highlight / double-click (no boxes checked)" --> Single["Immediate target"]
    Checked --> Action["Click 'Delete Selected (N)...' or press Delete"]
    Single --> Action
```

### Multi-Selector Controls
- **Checkbox Column (`✓`)**: Click any box to add or remove an app. Checked apps remain checked even if you clear the search box or switch filters.
- **Select All Button / `Ctrl+A`**: Checks all **currently visible non-system** apps (for instance, search `code` and click **Select All**). `[system]` packages are automatically skipped for safety.
- **Clear Button**: Unchecks every checked app across all views.
- **`Space` Key**: Toggles checkboxes for all currently highlighted rows in the table.
- **Header Sort on `✓`**: Click the `✓` column header to sort checked apps to the top or bottom of the table.
- **Live Totals**: Whenever 1 or more apps are checked, the header subtitle shows `· N checked`, the bottom status bar sums total app + data bytes, and the red button updates to **`Delete Selected (N)...`**.

---

## 4. Inspecting Data Before Deleting

Before opening the delete dialog, select a single app and click **Open Data Folder** in the bottom action bar to inspect its primary user data directory in your file manager (`xdg-open`), or hover over any row to see a tooltip listing up to 6 detected data paths and their calculated sizes.

---

## 5. Confirmation Dialog & Options

Clicking **Delete Selected (N)...** (or **Delete App + Data...**) opens `ConfirmDeleteDialog`:

1. **Applications to Uninstall**: Checkbox for each selected app (Flatpak, Snap, APT, or AppImage files/launchers).
   - Unchecking an app while leaving its data folders checked lets you **wipe app data only while keeping the app installed**.
2. **User Data, Config, Cache & Files**: Individual checkbox for each discovered directory (`~/.var/app/...`, `~/snap/...`, `~/.config/...`, `~/.local/share/...`, `~/.cache/...`, KDE `*rc` files, etc.) with exact sizes.
   - Use **Select All Data** or **App Only (No Data)** buttons to toggle all data paths at once.
3. **Options**:
   - **`Move user data folders to Trash instead of permanently deleting (recoverable)`**: Uses `gio trash` so user data folders can be restored from your Trash bin.
   - **`Also purge unused APT dependencies (apt-get autoremove --purge)`**: Shown whenever at least one APT package is selected.
   - **`Close N running process(es) cleanly (SIGTERM) before deleting`**: Shown when running processes of a selected app are detected.
4. **Live Space Footer**: Updates **Estimated space to free** (`Apps + Data/Files`) in real time as you toggle checkboxes.
5. **Cancel** is focused by default; click **Delete Selected** (or **Run Dry-Run Simulation** under `--dry-run`) to proceed.

---

## 6. Zenity Fallback Mode (`--zenity`)

When `--zenity` is passed (or `python3-gi` is missing):
1. A `zenity --list --checklist` window displays Flatpak, Snap, AppImage, and APT desktop apps with checkboxes in the `Select` column.
2. Check one or more apps and click **Delete Selected...** (or **Refresh** to reload).
3. A `zenity --question --default-cancel` confirmation prompt lists the selected apps and user data paths and offers:
   - **Delete App + Data**
   - **Uninstall App Only (Keep Data)**
   - **Cancel**
