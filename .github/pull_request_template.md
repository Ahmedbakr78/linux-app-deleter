## Summary
Describe what changed and why.

## Checklist
- [ ] `bash -n delete-app.sh install.sh` passes
- [ ] `shellcheck -S warning delete-app.sh install.sh` passes
- [ ] `xvfb-run -a python3 -m unittest discover -s tests -v` passes
- [ ] Tested interactively with `./delete-app.sh --dry-run`
- [ ] Updated `README.md` / `docs/` if behavior changed
