# Security Policy

## Safety & Privilege Boundaries

**Linux App & Data Deleter** handles destructive operations (package removal and home directory cleanup) and enforces strict structural safeguards:

1. **Non-Root Home Directory Deletion**: User configuration, cache, sandbox, and AppImage files inside `$HOME` are **never** passed to `pkexec` or deleted as `root`. All user file deletions run strictly under the current user's UID.
2. **Protected Path Denylist & Prefix Guard**: `is_safe_user_delete_path()` verifies that every user path sits strictly inside `os.path.realpath(os.path.expanduser("~"))` and rejects critical directories (`~`, `.config`, `.local`, `.local/share`, `.local/share/applications`, `.cache`, `.var/app`, `snap`, `Desktop`, `Documents`, `Downloads`, `Music`, `Pictures`, `Videos`, `.ssh`, `.gnupg`, etc.). Symlink roots are unlinked rather than traversed recursively.
3. **Strict Package Name Validation**: Before building privileged `apt-get` or `snap` commands for `pkexec`, package identifiers must match strict allowlist regular expressions (`VALID_APT_NAME_RE`, `VALID_FLATPAK_ID_RE`, `VALID_SNAP_NAME_RE`).
4. **Mandatory Confirmation & Cancel Default**: Every destructive operation requires explicit interactive confirmation (`ConfirmDeleteDialog` or `zenity --question --default-cancel`) with **Cancel** focused by default.
5. **No Telemetry or Network Calls**: `delete-app.sh` executes locally without any network connections or telemetry.

## Reporting a Vulnerability

If you discover a path-traversal bug, privilege-escalation flaw, command-injection vector, or unintended data-matching edge case, please open a private GitHub Security Advisory or an issue on [Ahmedbakr78/linux-app-deleter](https://github.com/Ahmedbakr78/linux-app-deleter/issues) with:
- Steps to reproduce (preferably using `--dry-run`)
- Affected package source (`flatpak`, `snap`, `apt`, `appimage`, or `leftover`)
- Distro, desktop environment, and Python/Zenity versions
