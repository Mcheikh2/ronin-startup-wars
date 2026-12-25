## What and why

A short description of the change and the reason for it. Link the issue if there is one.

## Checklist

- [ ] `godot --headless --path . -s res://tests/run_tests.gd` ends with exit code 0
- [ ] `GODOT=godot bash tools/lint.sh` ends with exit code 0
- [ ] New or changed rules have a test
- [ ] Random draws in the simulation are unchanged, or this changes every seed's story and
      `docs/BALANCE.md` was regenerated
- [ ] Saved fields are unchanged, or `SAVE_VERSION` was raised and `SaveCodec.migrate()` handles
      older saves
- [ ] Screens still fit at 80, 90 and 100% (the UI test checks this)
- [ ] Screenshots regenerated with the tour if the screens look different
- [ ] New assets are original or OFL fonts, and listed in `assets/ATTRIBUTION.md`
- [ ] `CHANGELOG.md` has a line under "Unreleased"
