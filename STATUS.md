# Status: Ronin: Startup Wars (G04)

Updated 2026-12-25. Status: **playable-slice**. Version 0.1.0, runs from source with Godot 4.5.1.
Independent review: **verified with issues** (verify agent, wave 1, 2026-12-25; `VERIFICATION.md`).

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
  saved 11 screenshots, all of which were looked at (`docs/screenshots/`);
- the review played two whole games in a real window with key and mouse events only, one of them at
  the 90% interface size (`tools/review/review_play.gd`).

## Review

The reviewer reproduced the README on a clean clone (import, 69 of 69 tests, lint, the balance table)
and found five defects, all fixed with a test each:

- medium: a save with out-of-range values (a market, office, trait or event card that does not exist)
  passed the shape check, loaded, and raised script errors in its first week; now refused with the
  field named;
- medium: at the fast speeds a HIRE button on a tab waiting for its rebuild could hire a different
  candidate from the one on the card (RAISE and REST were bound the same way); they now act on the
  person shown;
- low: a company that reached week 260 was dated "Y6 W01" and "VOL. 6"; now Y5 W52;
- low: CONTINUE on a damaged autosave did nothing; it now opens the load screen with the reason;
- low: `tools/lint.sh` failed when scratch scripts sat under `captures/`; the README described
  `records.json` wrongly.

It also found that the first headless import of a fresh clone crashes inside Godot 4.5.1 in about
one clone in three on this machine (7 of 20, at the builder's commit too). The wave-2 fixes measured
it: with Godot's threaded import, 5 of 12 fresh clones crashed when Godot had run on the machine
before; with the project importing on one thread (now committed), 0 of 12 did, nor any of 12 with an
empty Godot home (`VERIFICATION.md`, "Wave 2 fixes"). The cause in the engine was not found, so the
README keeps "run the import again" as a fallback, and the CI workflow still retries it.

## Evidence

| What | Result | Where |
|---|---|---|
| Tests | 73 passed, 0 failed, 1,177 checks, exit code 0 (69 before the review, all reproduced; again on a fresh clone in wave 2) | `tests/last-run.txt` |
| First import of a fresh clone | one-thread import: 0 of 24 crashed (12 with an empty Godot home, 12 with a used one); threaded: 5 of 12 with a used home | `VERIFICATION.md`, "Wave 2 fixes" |
| Runner exit code on failure | 1, checked with a throwaway failing suite; seen again when the review ran its new tests on the old code (4 failed, exit 1) | `docs/DECISIONS.md` (Testing), `VERIFICATION.md` |
| Strict analyzer pass | 52 scripts loaded, 0 failed | `tools/lint.sh` |
| Balance, 200 seeds | balanced 73% wins, aggressive 9%, frugal 12%, random 0% (re-run by the review: identical) | `docs/BALANCE.md` |
| Saves written by the game | 9,728 round trips over 120 bot games, none refused, every state hash identical | `tools/review/probe_no_false_refusals.gd` |
| Weekly tick | 266 to 380 µs mean over 5 runs | `docs/PERFORMANCE.md` |
| Late-game frame, fastest speed | p50 1.00 ms, p99 3.13 ms, max 86 ms (final run) | `docs/PERFORMANCE.md` |
| Screenshots | 11 real frames from one tour run, re-checked after the review fixes; 5 review captures | `docs/screenshots/README.md` |

## Not done or not checked

- **No exported build.** Godot export templates are not installed on this machine, so no export was
  attempted. Run with `godot --path .`.
- **First import: the engine's crash is avoided, not fixed.** The project imports on one thread,
  which avoided Godot 4.5.1's crash in every trial; if an import still stops, run it again (README).
- **Not played by a person.** All play so far was by tests, bots, the tour and the reviewer's
  scripted key and mouse input.
- **Windows 11 only.** Linux and macOS have not been run.
- **Sound not judged by ear.** Effects and music are synthesised and play without errors.
- **Display modes** (fullscreen, window sizes) are saved and read back but were not applied on a
  real display in any run.
- **CI workflow written, never run.**
- **Known hitch:** at the fast clock speeds with a big team, the open Team or News tab is rebuilt
  once a second (one long frame of roughly 90 to 240 ms in the benchmark runs).
- **Interface sizes** stop at 100%.
- **Rival headlines repeat** (one line per kind of rival action).

## Next steps

1. Update the team and news rows in place to remove the hitch.
2. Playtest full games with people; then a balance pass, starting with the developer tools market.
3. Export builds once templates are installed; first runs on Linux and macOS.
4. Run CI on a hosted repository; tune the sound by ear; a responsive layout above 100%; more rival
   headlines, picked without drawing from the game's random stream.
