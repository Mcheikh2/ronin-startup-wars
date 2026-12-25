# Status: Ronin: Startup Wars (G04)

Updated 2026-12-25. Status: **playable-slice**. Version 0.1.0, runs from source with Godot 4.5.1.

## Where it stands

The whole game is built and works end to end: main menu, new company setup, five years of weekly
play with every required system, 40 event cards with delayed consequences, the board deck, both
endings and the final edition, pause menu, settings, save slots, autosave, a six-memo tutorial and
records of finished companies.

It was driven by input and seen working:

- the UI tests press the buttons of every tab and of the work area, send real mouse clicks and key
  events, use every hotkey, and play bot-driven sessions to the end screen;
- the screenshot tour played a full 252-week game in a real 1600 x 900 window through the game's
  own handlers and key bindings, checked every week against a headless copy of the same seed, and
  saved 11 screenshots, all of which were looked at (`docs/screenshots/`).

## Evidence

| What | Result | Where |
|---|---|---|
| Tests | 69 passed, 0 failed, 1,130 checks, exit code 0 | `tests/last-run.txt` |
| Runner exit code on failure | 1, checked with a throwaway failing suite | `docs/DECISIONS.md` (Testing) |
| Strict analyzer pass | 52 scripts loaded, 0 failed | `tools/lint.sh` |
| Balance, 200 seeds | balanced 73% wins, aggressive 9%, frugal 12%, random 0% | `docs/BALANCE.md` |
| Weekly tick | 266 to 380 µs mean over 5 runs | `docs/PERFORMANCE.md` |
| Late-game frame, fastest speed | p50 1.00 ms, p99 3.13 ms, max 86 ms (final run) | `docs/PERFORMANCE.md` |
| Screenshots | 11 real frames from one tour run, re-checked against a later run | `docs/screenshots/README.md` |

## Not done or not checked

- **No exported build.** Godot export templates are not installed on this machine, so no export was
  attempted. Run with `godot --path .`.
- **Not played by a person.** All play so far was by tests, bots and the tour.
- **Windows 11 only.** Linux and macOS have not been run.
- **Sound not judged by ear.** Effects and music are synthesised and play without errors.
- **Display modes** (fullscreen, window sizes) are saved and read back but were not applied on a
  real display in any run.
- **CI workflow written, never run.**
- **Known hitch:** at the fast clock speeds with a big team, the open Team or News tab is rebuilt
  once a second (one long frame of roughly 90 to 240 ms in the benchmark runs).
- **Interface sizes** stop at 100%.

## Next steps

1. Update the team and news rows in place to remove the hitch.
2. Playtest full games with people; then a balance pass, starting with the developer tools market.
3. Export builds once templates are installed; first runs on Linux and macOS.
4. Run CI on a hosted repository; tune the sound by ear; a responsive layout above 100%.
