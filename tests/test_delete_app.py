"""Automated tests for delete-app.sh, install.sh, and packaging metadata."""

import os
import re
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT_DIR = Path(__file__).resolve().parent.parent
DELETE_SCRIPT = ROOT_DIR / "delete-app.sh"
INSTALL_SCRIPT = ROOT_DIR / "install.sh"
BUILD_DEB_SCRIPT = ROOT_DIR / "packaging" / "build-deb.sh"


def load_embedded_module():
    """Extract and execute the embedded Python module from delete-app.sh."""
    source = DELETE_SCRIPT.read_text(encoding="utf-8")
    match = re.search(r"<<'PYEOF'\n(.*?)\nPYEOF", source, re.S)
    if not match:
        raise AssertionError("Embedded Python block not found in delete-app.sh")
    namespace = {"__name__": "delete_app_embedded"}
    exec(compile(match.group(1), str(DELETE_SCRIPT), "exec"), namespace)
    return namespace


class ShellAndPackagingTests(unittest.TestCase):
    def test_bash_syntax(self):
        for script in (DELETE_SCRIPT, INSTALL_SCRIPT, BUILD_DEB_SCRIPT):
            res = subprocess.run(["bash", "-n", str(script)], capture_output=True, text=True)
            self.assertEqual(res.returncode, 0, f"{script.name}: {res.stderr}")

    def test_cli_help_flags(self):
        for script in (DELETE_SCRIPT, INSTALL_SCRIPT):
            res = subprocess.run([str(script), "--help"], capture_output=True, text=True)
            self.assertEqual(res.returncode, 0, res.stderr)
            self.assertIn("Usage:", res.stdout)

    def test_zenity_checklist_configuration(self):
        src = DELETE_SCRIPT.read_text(encoding="utf-8")
        self.assertIn("--checklist", src)
        self.assertIn('--column="Select"', src)
        self.assertIn("--hide-column=2", src)
        self.assertIn("--print-column=2", src)

    def test_no_emoji_characters_in_ui_scripts(self):
        # Ensure clean ASCII/text + GTK symbolic icons without emoji codepoints.
        emoji_re = re.compile(r"[\U0001F300-\U0001FAFF\u2600-\u27BF]")
        for path in (DELETE_SCRIPT, INSTALL_SCRIPT):
            text = path.read_text(encoding="utf-8")
            self.assertIsNone(emoji_re.search(text), f"Emoji/symbol found in {path.name}")

    def test_rounded_icons_and_install_uninstall_dry_home(self):
        logo_docs = ROOT_DIR / "docs" / "assets" / "logo-rounded.png"
        self.assertTrue(logo_docs.is_file())
        for sz in (512, 256, 128, 64, 48):
            icon_file = ROOT_DIR / "data" / "icons" / f"{sz}x{sz}" / "apps" / "io.github.ahmedbakr78.LinuxAppDeleter.png"
            self.assertTrue(icon_file.is_file(), f"Missing icon size {sz}")

        with tempfile.TemporaryDirectory() as tmp_home:
            env = dict(os.environ, HOME=tmp_home)
            res_in = subprocess.run([str(INSTALL_SCRIPT)], env=env, capture_output=True, text=True)
            self.assertEqual(res_in.returncode, 0, res_in.stderr)
            bin_p = Path(tmp_home) / ".local" / "bin" / "delete-app"
            desk_p = Path(tmp_home) / ".local" / "share" / "applications" / "io.github.ahmedbakr78.LinuxAppDeleter.desktop"
            icon_p = Path(tmp_home) / ".local" / "share" / "icons" / "hicolor" / "256x256" / "apps" / "io.github.ahmedbakr78.LinuxAppDeleter.png"
            self.assertTrue(bin_p.is_file())
            self.assertTrue(desk_p.is_file())
            self.assertTrue(icon_p.is_file())

            res_un = subprocess.run([str(INSTALL_SCRIPT), "--uninstall"], env=env, capture_output=True, text=True)
            self.assertEqual(res_un.returncode, 0, res_un.stderr)
            self.assertFalse(bin_p.exists())
            self.assertFalse(desk_p.exists())
            self.assertFalse(icon_p.exists())


class SafetyAndEngineTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.mod = load_embedded_module()

    def test_safe_user_delete_path_guard(self):
        is_safe = self.mod["is_safe_user_delete_path"]
        home = self.mod["HOME"]

        unsafe_paths = [
            "",
            "/",
            "/etc",
            "/usr/bin",
            home,
            os.path.join(home, ".config"),
            os.path.join(home, ".config", "linux-app-deleter"),
            os.path.join(home, ".local"),
            os.path.join(home, ".local", "share"),
            os.path.join(home, ".local", "share", "applications"),
            os.path.join(home, ".cache"),
            os.path.join(home, ".var"),
            os.path.join(home, ".var", "app"),
            os.path.join(home, "snap"),
            os.path.join(home, "Documents"),
            os.path.join(home, "Documents", "important.pdf"),
            os.path.join(home, "Downloads"),
            os.path.join(home, "Music"),
            os.path.join(home, ".ssh"),
            os.path.join(home, ".ssh", "id_ed25519"),
            os.path.join(home, ".gnupg"),
            os.path.join(home, "AppImages"),
            os.path.join(home, "Applications"),
        ]
        for p in unsafe_paths:
            self.assertFalse(is_safe(p), f"Unsafe path must be rejected: {p}")

        safe_paths = [
            os.path.join(home, ".var", "app", "com.example.App"),
            os.path.join(home, ".var", "app", "com.example.App", "cache"),
            os.path.join(home, "snap", "firefox"),
            os.path.join(home, ".config", "obsidian"),
            os.path.join(home, ".config", "akregatorrc"),
            os.path.join(home, "AppImages", "demo.AppImage"),
            os.path.join(home, "Applications", "DemoApp"),
            os.path.join(home, ".local", "share", "applications", "demo.desktop"),
        ]
        for p in safe_paths:
            self.assertTrue(is_safe(p), f"Valid app/data path rejected: {p}")

    def test_features_catalog_completeness(self):
        catalog = self.mod["APP_FEATURES_CATALOG"]
        self.assertGreaterEqual(len(catalog), 20)
        for cat, title, desc, action in catalog:
            self.assertTrue(cat and title and desc)
            self.assertTrue(action == "none" or ":" in action)

    def test_format_and_parse_sizes(self):
        fmt = self.mod["format_bytes"]
        parse = self.mod["parse_human_size"]
        self.assertEqual(fmt(None), "Calculating...")
        self.assertEqual(fmt(0), "0 B")
        self.assertEqual(fmt(512), "512 B")
        self.assertEqual(fmt(2048), "2.00 KB")
        self.assertEqual(parse("865.0\xa0MB"), int(865.0 * 1024 * 1024))
        self.assertEqual(parse("1.5 GB"), int(1.5 * 1024 ** 3))

    def test_extract_exec_target(self):
        extract = self.mod["extract_exec_target"]
        base1, full1 = extract("env DESKTOPINTEGRATION=1 /home/user/AppImages/stacer.appimage")
        self.assertEqual(base1, "stacer.appimage")
        self.assertEqual(full1, "/home/user/AppImages/stacer.appimage")

        base2, _full2 = extract('/bin/bash -c "~/Applications/Vicinae.AppImage toggle"')
        self.assertEqual(base2, "Vicinae.AppImage")

    def test_cache_and_reverse_dns_correlation(self):
        home = self.mod["HOME"]
        AppEntry = self.mod["AppEntry"]
        attach = self.mod["attach_user_data_paths"]
        _normalized_tokens = self.mod["_normalized_tokens"]

        with tempfile.TemporaryDirectory(prefix="appdel_corr_", dir=home) as tmp_base:
            cfg = Path(tmp_base) / ".config"
            cache = Path(tmp_base) / ".cache"
            cfg.mkdir()
            cache.mkdir()
            helium_dir = cfg / "net.imput.helium"
            helium_dir.mkdir()
            helium_cache = cache / "helium"
            helium_cache.mkdir()
            chrom_dir = cfg / "chromium"
            chrom_dir.mkdir()
            rc_file = cfg / "akregatorrc"
            rc_file.write_text("[General]\n", encoding="utf-8")

            fake_index = {
                "helium": [(str(helium_dir), "Config"), (str(helium_cache), "Cache")],
                "net.imput.helium": [(str(helium_dir), "Config")],
                "chromium": [(str(chrom_dir), "Config")],
                "akregator": [(str(rc_file), "Config")],
            }

            a_helium = AppEntry(
                key="local:helium",
                name="helium",
                pkg_id="~/.local/bin/helium.AppImage",
                source="appimage",
                source_label="AppImage",
                summary="",
                icon_name="application-x-executable",
                app_size_bytes=100,
                match_tokens=tuple(sorted(_normalized_tokens(["helium"]))),
            )
            a_akreg = AppEntry(
                key="apt:akregator",
                name="Akregator",
                pkg_id="akregator",
                source="apt",
                source_label="APT",
                summary="",
                icon_name="akregator",
                app_size_bytes=100,
                match_tokens=tuple(sorted(_normalized_tokens(["akregator", "Akregator"]))),
            )
            attach([a_helium, a_akreg], fake_index)
            self.assertTrue(any(d.path == str(helium_dir) for d in a_helium.data_paths))
            self.assertTrue(any(c.path == str(helium_cache) for c in a_helium.cache_paths))
            self.assertFalse(any(d.path == str(chrom_dir) for d in a_helium.data_paths))
            self.assertTrue(any(d.path == str(rc_file) for d in a_akreg.data_paths))

    def test_dry_run_and_temp_delete(self):
        home = self.mod["HOME"]
        _delete_user_path = self.mod["_delete_user_path"]
        cache_root = Path(home) / ".cache"
        cache_root.mkdir(exist_ok=True)
        with tempfile.TemporaryDirectory(prefix="appdel_test_", dir=str(cache_root)) as tmpd:
            target = os.path.join(tmpd, "sample.txt")
            Path(target).write_text("data", encoding="utf-8")
            logs = []
            errs = []
            _delete_user_path(target, use_trash=False, dry_run=True, log_fn=logs.append, errors=errs)
            self.assertTrue(os.path.exists(target))
            self.assertFalse(errs)
            self.assertTrue(any("[DRY RUN]" in line for line in logs))

            _delete_user_path(target, use_trash=False, dry_run=False, log_fn=logs.append, errors=errs)
            self.assertFalse(os.path.exists(target))
            self.assertFalse(errs)

    @unittest.skipUnless(
        os.environ.get("DISPLAY") or os.environ.get("WAYLAND_DISPLAY"),
        "Requires an active X11 or Wayland display",
    )
    def test_gtk_themes_multiselect_caches_and_dialogs(self):
        AppDeleterWindow = self.mod["AppDeleterWindow"]
        ConfirmDeleteDialog = self.mod["ConfirmDeleteDialog"]
        FeaturesDialog = self.mod["FeaturesDialog"]
        Gtk = self.mod["Gtk"]

        win = AppDeleterWindow(dry_run=True, theme_override="light")
        try:
            self.assertEqual(win.theme_mode, "light")
            win._apply_theme("dark", persist=False)
            self.assertEqual(win.theme_mode, "dark")
            win._apply_theme("light", persist=False)
            self.assertEqual(win.theme_mode, "light")

            self.assertGreater(len(win.apps), 0)
            if win.sort_model.iter_n_children(None) >= 2:
                win._on_cell_toggled(None, "0")
                win._on_cell_toggled(None, "1")
                selected = win._get_selected_apps()
                self.assertEqual(len(selected), 2)
                self.assertIn("Delete Selected (2)", win.delete_btn.get_label())

                dlg = ConfirmDeleteDialog(win, selected, [], dry_run=True)
                plan = dlg.get_plan()
                self.assertIsInstance(plan["uninstall_apps"], list)
                dlg.destroy()

                win._clear_checked()
                self.assertEqual(len(win.checked_keys), 0)
                self.assertFalse(win.btn_clear_sel.get_sensitive())

                sel = win.tree.get_selection()
                sel.select_path(Gtk.TreePath.new_from_string("0"))
                win._toggle_highlighted_checks()
                self.assertEqual(len(win.checked_keys), 1)
                win._toggle_highlighted_checks()
                self.assertEqual(len(win.checked_keys), 0)

            # Test 64-bit integer (>2 GiB) size storage & Caches mode switching
            large_bytes = 10 * 1024 ** 3
            it = win.store.get_iter_first()
            if it is not None:
                win.store.set_value(it, win.COL_APP_SIZE_VAL, large_bytes)
                win.store.set_value(it, win.COL_DATA_SIZE_VAL, large_bytes)
                self.assertEqual(win.store.get_value(it, win.COL_DATA_SIZE_VAL), large_bytes)

            win.btn_mode_caches.set_active(True)
            self.assertEqual(win.mode, win.MODE_CACHES)
            win.btn_mode_apps.set_active(True)

            fdlg = FeaturesDialog(win)
            fdlg.destroy()
        finally:
            win.destroy()


if __name__ == "__main__":
    unittest.main()
