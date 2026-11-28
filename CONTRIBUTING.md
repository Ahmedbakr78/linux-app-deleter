# Contributing to Linux App & Data Deleter

Thank you for helping make **Linux App & Data Deleter** safer and cleaner!

## Local Setup

Clone the repository and verify dependencies on Ubuntu / Debian / Zorin OS:

```bash
git clone https://github.com/Ahmedbakr78/linux-app-deleter.git
cd linux-app-deleter
sudo apt-get update
sudo apt-get install -y python3-gi gir1.2-gtk-3.0 zenity shellcheck xvfb
```

## Running Checks Locally

Run all syntax, ShellCheck, and automated unit/GUI tests before opening a pull request:

```bash
bash -n delete-app.sh install.sh
shellcheck -S warning delete-app.sh install.sh
xvfb-run -a python3 -m unittest discover -s tests -v
```

For manual GUI testing without touching any system packages or files, always use dry-run mode:

```bash
./delete-app.sh --dry-run
```

## Pull Request Guidelines

- Keep `delete-app.sh` self-contained with zero third-party `pip` dependencies.
- Never bypass `is_safe_user_delete_path()` or pass user `$HOME` paths to `pkexec`.
- Maintain strict package name regex validation (`VALID_APT_NAME_RE`, `VALID_FLATPAK_ID_RE`, `VALID_SNAP_NAME_RE`).
- Keep **Cancel** as the default focused button in all confirmation dialogs.
- Add or update tests in `tests/test_delete_app.py` and documentation in `docs/` when changing discovery or deletion behavior.
