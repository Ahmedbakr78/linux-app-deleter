# Usage, Themes & Power Features Guide

This guide covers all workflows, themes, cleanup tools, and multi-selector shortcuts in **Linux App & Data Deleter** ([`delete-app.sh`](../delete-app.sh)).

---

## 1. Launching & Installing

### Run Directly
```bash
./delete-app.sh
./delete-app.sh --light     # Launch in White / Light Mode
./delete-app.sh --dark      # Launch in Dark Mode
./delete-app.sh --dry-run   # Simulate without touching files or packages
./delete-app.sh --all       # Start in All APT view
./delete-app.sh --zenity    # Lightweight Zenity checklist dialog
```

### Install for All Users (`.deb` Package — Recommended)
```bash
sudo apt install ./linux-app-deleter_2.0.0_all.deb
delete-app
```

### Install for Current User Only
```bash
curl -fsSL https://raw.githubusercontent.com/Ahmedbakr78/linux-app-deleter/main/install.sh | bash
```

---

## 2. White (Light) Mode & Dark Mode

Use the **Light / Dark** toggle buttons in the top-right HeaderBar to switch themes instantaneously without restarting. Your choice is saved automatically to `~/.config/linux-app-deleter/settings.json`.

---

## 3. Four View Modes

1. **Apps** *(default)* — Desktop apps from Flatpak, Snap, APT, and AppImage / Local Apps.
2. **All APT** — All manually installed APT packages alongside desktop apps.
3. **Caches** — Lists only apps with detected cache directories (`~/.cache/*`, `~/.var/app/<id>/cache`, `~/snap/<pkg>/common/.cache`), automatically sorted by **Largest Data** so you can reclaim disk space without uninstalling apps.
4. **Leftovers** — Surfaces orphaned `~/.var/app/*`, `~/snap/*`, and broken local `.desktop` launchers left behind by previously removed apps.

---

## 4. Multi-Selector & Filters

- **Select Column**: Click checkboxes in the leftmost **Select** column to queue multiple apps or cache targets.
- **Select All (`Ctrl+A`) / Clear**: Quickly check all visible non-system items matching your current search or source filter, or clear all checks at once.
- **Spacebar**: Toggles checkboxes on highlighted row(s).
- **Hide System Toggle**: Hides `[system]` core OS/runtime items from view.
- **Sort Dropdown**: Instantly switch between `Name (A-Z)`, `Largest Data`, `Largest App`, `Checked First`, and `Source`.

---

## 5. Details Inspector, Tools & Features Hub

- **Inspector**: Toggle the right-hand panel to inspect app footprint, cache size, active running status (**Stop App** button), and open or wipe individual folders (`Wipe Data Only`, `Sweep Cache`).
- **Tools**: One-click access to **Sweep All App Caches Only**, **Leftover Data**, **Clean Unused Flatpak Runtimes** (`flatpak uninstall --unused`), **APT Autoremove & Clean**, and **Export Audit Report** (`JSON` / `CSV` / `Markdown`).
- **Features**: Click **Features** in the HeaderBar to browse and search all 24 built-in features and jump directly to any mode or tool.
- **Dry Run**: Toggle **Dry Run** in the HeaderBar anytime to preview commands and paths safely without modifying your system.
