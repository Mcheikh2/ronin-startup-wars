# Verification: Ronin: Startup Wars (G04)

Independent review by the verify agent, wave 1, on 2026-12-25. The reviewer did not build the game.
The job was to find out what is true, fix what is broken and leave an honest record.

**Verdict: verified with issues.** The builder's claims reproduce: the project imports, all 69 of the
builder's tests pass on a clean clone, the balance table re-runs to the same numbers, the screenshot
tour replays its game exactly, and a whole game can be played in a real window with key and mouse
input alone. The review found five defects in the game, two of them medium (a hand-damaged save could
load and then raise script errors; a HIRE button on a tab waiting for its rebuild could hire someone
other than the person on the card), and fixed all five, with a test for each. It also found that the
README's first step, the headless import, crashes inside Godot 4.5.1 in about one fresh clone in
three on this machine (at the builder's commit too); a second run finishes it, and the README and the
CI workflow now say and do that. Nothing critical or high is open. What remains is what the builder
already listed as not done (no exported build, no person has played it, Windows only, sound not judged
by ear, display modes not applied), the import crash, and low-severity notes.

## Environment

| | |
|---|---|
| Machine | Windows 11 Pro 10.0.26300, Git Bash; NVIDIA GeForce RTX 5070 Ti (OpenGL 3.3, Compatibility renderer, from the engine's start-up line) |
| Engine | Godot 4.5.1.stable.official.f62fdbde1, console build from the shared `tools/godot-4.5.1/` (`$GODOT`) |
| Memory | `tools/mem-guard.sh 3` before every heavy step: 25 to 29 GB available each time, "go" |
| Repository at the start | branch `master`, `HEAD` 4ef619b, working tree clean, no remote |
| Not available | Godot export templates (not installed, so no export was attempted); Docker (stopped, not used); no network, keys or paid services were used |

Every Godot run below was a foreground process with a timeout; each exited by itself with code 0
unless stated. Commands are run from the project folder unless stated; `$GODOT` is the console build.

## 1. Reproduced as a newcomer (builder's commit 4ef619b)

A fresh clone was made inside the git-ignored `captures/` folder and the README's steps were followed.

| Command | Result |
|---|---|
| `git clone "E:/MCHEIKH - WORKSPACE/ronin-apps/games/ronin-startup-wars/." captures/review/clone` | clean copy of 4ef619b |
| `"$GODOT" --headless --path . --import` (in the clone) | exit 0, about 7 s, no errors or warnings |
| `"$GODOT" --headless --path . -s res://tests/run_tests.gd` (in the clone) | **69 passed, 0 failed, 1,130 checks, 27.4 s, exit 0**; no engine errors in the log. Matches the builder's claim (69 passed). |
| `GODOT="$GODOT" bash tools/lint.sh` (in the clone) | 52 scripts loaded, 0 failed, exit 0 |
| `GODOT="$GODOT" bash tools/lint.sh` (in the project folder, with the reviewer's probe scripts under `captures/`) | **exit 1**, "107 scripts loaded, 1 failed": the lint walked into scratch folders (defect D4, fixed) |
| `"$GODOT" --headless --path . -s res://tools/balance.gd -- --seeds=200 --out="<captures/review/BALANCE-review.md>"` | table identical to `docs/BALANCE.md` row for row (balanced 73%: 138 ARR wins, 8 exits, 23 bankrupt, 31 five years up; aggressive 9%; frugal 12%; random 0%); 34.6 s for 119,427 weeks, 289.4 µs a week (the builder measured 41.1 s on the same machine) |

### The first import crashes about one time in three

At the end of the review the same newcomer steps were repeated on a fresh clone of b4462ff, then the
last commit: the import **crashed** (exit code 139, "Segmentation fault" from Git Bash, after about 9 s),
and the tests then failed (72 passed, 1 failed: `test_menu_setup_and_tutorial` reported that the two
fonts' `.fontdata` files could not be opened). Running the import a second time in the same clone
finished it (exit 0, both `.fontdata` files present) and the tests passed (73 passed, 0 failed).

| Trial (each a fresh clone, first import) | Crashed |
|---|---|
| b4462ff, 4 clones | 2 |
| builder's commit 4ef619b, 4 clones (plus the first clone of section 1, which did not crash) | 1 of 5 |
| b4462ff, 10 clones, alternated with the next row | 4 |
| b4462ff, 10 clones, with `override.cfg` setting `editor/import/use_multiple_threads=false` | 4 |
| b4462ff, 6 clones, with `--verbose` | 0 |
| 1e5877c (differs from b4462ff only in documents and the CI workflow), 1 clone, at the very end | 0 |
| a bare project holding only the two font files, 10 tries | 0 |
| a bare project holding the two fonts and the project's committed `.ttf.import` files, 10 tries | 4 (after the fonts were written, at shutdown) |

Without `--verbose` or `override.cfg`, 7 of 20 first imports of the real project crashed, most of them
silently while importing `Archivo-Variable.ttf`. Godot printed nothing there; the crashes that came
at the end of a run instead (one with the real project, all four in the bare project) printed
"CrashHandlerException: Program crashed with signal 11" with no usable backtrace (the release build
has no debug symbols), and Windows logged no application error. Single-threaded import does not
avoid it. The cause is inside the engine and was not found; the project cannot fix it in its own code.
The README's install step now says to run the import again if it crashes, and the CI workflow (never
run) retries the import once.

## 2. Features exercised

### Real-input playtests in a window

`tools/review/review_play.gd` plays one whole game in a 1600 x 900 window using only key and mouse
events pushed through `Input`, the way the operating system delivers them. No simulation action is
called directly. Card choices are the balanced bot's picks, pressed as number keys; the other
decisions follow a few simple rules (launch when ready, hire while the runway is long, move office
when nearly full, sell 20% when the runway is short).

**Run 1, builder's code** (`... -s res://captures/review/probes/review_play.gd -- --out=<captures/review/play1>`, the driver as it was then):
the setup screen took a typed name and refused the letter in a typed seed ("31x337" became "31337");
START by click; six tutorial memos closed with Enter; Space and `=` `=` ran the clock at the fastest
speed; Esc opened the pause menu and paused the clock; a click at a quarter of the master volume slider
set it to 0.25, which was read back from `settings.cfg`; F5 in week 44, three weeks played, F9 brought
back week 44 with the same state hash; the company ran to week 260 ("Five years up", ARR $106k) with
26 launches by the L key and 64 event cards answered by number keys (the final edition's LAUNCHES 26
and DECISIONS 64 agree), one hire and a pre-seed round by mouse click before week 30; the final edition
showed; Esc returned to the menu with the records line "1 COMPANY FOUNDED / 0 WON / BEST ARR $106K";
`records.json` was written (281 bytes); 0 engine errors or warnings. Two things went wrong in the
driver, not the game: its interface-size step ended at 80% instead of 90%, and after that its clicks
were sent at unscaled coordinates and missed, so the counts it printed for office moves and SELL clicks
were attempts, not actions (the office never moved). This run is where the final edition's "VOL. 6"
and "Y6 W01" were seen (defect D3).

**Run 2, fixed code and fixed driver** (clicks go through the window's final transform):

```sh
"$GODOT" --path . --resolution 1600x900 -s res://tools/review/review_play.gd -- --out="E:/MCHEIKH - WORKSPACE/ronin-apps/games/ronin-startup-wars/captures/review/play2"
```

32 s, exit 0, 0 engine errors or warnings. The interface size was set to 90% at week 30 by a click on
its list and the arrow keys (window content scale 0.90, read back from `settings.cfg`), and the rest of
the game was played at 90%. Counted from the company after each action: 15 launches by L, 1 hire, 1 pay
raise, 1 office move and 3 funding pitches (2 rounds raised) by mouse click; 24 cards answered by
number key (the final edition's DECISIONS 24 agrees); F5/F9 again restored the same state hash. The
company went bankrupt in week 102 after moving into the co-working corner with two people; the
bankrupt final edition and the menu after it (no CONTINUE, since a finished company leaves no
autosave) were looked at.

### Probes (headless; all in `tools/review/`)

| Command | Result |
|---|---|
| `"$GODOT" --headless --path . -s res://tools/review/probe_strategies.gd` (200 seeds a mode) | Card choices matter and naive play loses: balanced bot 73%; same bot but always the first card choice 66%, always the last 49%, random card choices 50%; a founder alone who only launches 0% (109 bankrupt, 91 five years up); doing nothing 0% (200 bankrupt). |
| `"$GODOT" --headless --path . -s res://tools/review/probe_saves.gd`, builder's code | 21 hand-damaged saves that pass the shape check (market 99, office -1 and 99, price step 99, trait 99, unknown event card, scheduled choice 9, short history, all-zero split, outcome 42, week -5 and others): **all 21 loaded**, and 13 raised script errors within three weeks of play (for example "Out of bounds get index '99'" in `market()`). Defect D1. |
| same, after the fix | all 21 refused with the field named, 0 script errors |
| `"$GODOT" --headless --path . -s res://captures/review/probes/probe_stale_hire.gd`, builder's code | the team tab showed candidate "Xiu Yilmaz"; after four weeks at speed 3 with the tab still waiting for its rebuild, the list had been replaced; pressing the card's HIRE **hired "Femi Novak"**. Defect D2. (This probe has an absolute path in it and was not committed; the UI test below does the same check.) |
| same, after the fix | no hire; the game says the person is no longer looking |
| `"$GODOT" --headless --path . -s res://tools/review/probe_no_false_refusals.gd` | the new range check against saves the game writes itself: 4 bot policies x 30 seeds, saved and read back every 3 weeks and at every waiting card: **9,728 round trips, 0 refused, 0 state-hash differences**, 3,566 of them with a card waiting; 80.3 s |
| `"$GODOT" --headless --path . -s res://tools/review/probe_save_fuzz.gd`, fixed code | every number of a week-120 save with a card waiting, one at a time, set to -1, 1e9 and 0.5: 435 files, 54 refused, 381 loaded and played three weeks without an engine error, 0 broke |
| `"$GODOT" --headless --path . -s res://tools/review/probe_long_name.gd -- --out=<scratch>` and the same with `--resolution 1600x900` in a window | the longest name the setup allows (28 "W"s): every tab, the event card, the board deck and the final edition fit the canvas at 100% and 80%; in the window pictures the top bar cuts the name with an ellipsis and the headline wraps to two lines |

### Error paths and invalid input seen working

Seed field refuses letters (run 1); an empty name gets a generated one and an empty seed becomes 1
(read in `setup_screen.gd` and `company_sim.gd`); damaged and newer saves are refused with a reason
(builder's tests, and now out-of-range values too); CONTINUE on a damaged autosave says why (fixed,
seen in a window); buttons on a stale tab no longer act on the wrong person (fixed, tested).

## 3. Screenshots checked

All eleven builder screenshots in `docs/screenshots/` were opened and looked at: each is a real
1600 x 900 frame of the game and matches its caption. Notes: in 08 the "story so far" repeats a rival
headline ("... LAUNCHES A NEW VERSION; KEYNOTE FEATURES A FOG MACHINE"), because each kind of rival
action has one line; 11 lists the road's moves and two of the four rounds, which is the end screen's
sampling by design (`MAX_MILESTONES`).

After the fixes the tour was run again into a scratch folder:

```sh
"$GODOT" --path . --resolution 1600x900 -- --ronin-shots="E:/MCHEIKH - WORKSPACE/ronin-apps/games/ronin-startup-wars/captures/review/tour-after"
```

It printed the same three lines as the builder's run (seed 2276 ended in week 252, ARR 10018038; every
week matched the headless copy; 11 shots). 01, 02, 08 and 11 are byte-identical to the committed files;
the other seven differ only in what moves in real time (06 compared by eye). The eleven still show the
current build.

Five new screenshots were captured by the reviewer from the fixed build, looked at, and added to
`docs/screenshots/` with their commands in `docs/screenshots/README.md`:
`review-team-week-182.png`, `review-final-edition-year-five.png`,
`review-continue-damaged-autosave.png` (from `tools/review/review_shots.gd`, which printed 0 engine
errors), and `review-playtest-90-percent.png`, `review-playtest-bankrupt.png` (from run 2 above).

## 4. Code review

- **Architecture.** The simulation is plain `RefCounted` code over packed arrays with one seeded
  random generator and a state hash; the screens read it and call its public actions. A test plays the
  same seed with and without the screens and compares hashes, and the tour checks itself against a
  headless copy every week. This held in every run of the review. The code is readable and typed;
  `company_sim.gd` is long (about 1,950 lines) but ordered by system.
- **Tests.** Meaningful: they press real buttons, push real key and mouse events, check effects in
  numbers, and fail the run on any engine error or warning. Three of the review's new tests were run
  against the builder's code and failed there, as they should (39 passed, 4 failed in that run: the
  range test, the stale-tab test, and `test_sim_rules.gd`, which cannot load where `Fmt.year_of` does
  not exist, plus the next file's engine-problem check that this load error tripped).
- **Performance.** The weekly tick is a few hundred microseconds; the known hitch is the once-a-second
  rebuild of the Team or News tab at fast speeds, which the builder measured and lists. The review's fix
  for the stale buttons keeps that throttle rather than rebuilding every week.
- **Security boundaries.** The game reads only its own files in the user folder: `settings.cfg`
  (`ConfigFile`, values clamped), `records.json` and saves (`JSON`, type-checked, and now range-checked).
  No network, no `OS.execute`, no `str_to_var` or `bytes_to_var`, no loading of scripts or resources
  from user files (searched in `src/`, `addons/` and `tools/`). Hand-damaged saves were the way to
  break the simulation; after the fix, a fuzz of every number in a save (145 fields, the first entry
  of each list, each set to -1, 1e9 and 0.5) gave 54 refusals, 381 loads that played three weeks
  cleanly and 0 engine errors. Values in range are still trusted, as `SECURITY.md` says (a save can
  be edited to hold any amount of cash).
- **Licences.** Code MIT, original assets CC BY 4.0 (art is drawn from code, sound is synthesised),
  Archivo and Space Grotesk under SIL OFL 1.1 with their licence files bundled, Godot (MIT, not bundled)
  and `actions/checkout` (MIT, CI only) in `THIRD_PARTY_NOTICES.md`.
- **Open-source files.** Everything `coordination/CONVENTIONS.md` section 7 lists is present: README,
  LICENSE, ASSETS_LICENSE, CONTRIBUTING, CODE_OF_CONDUCT, SECURITY, CHANGELOG, ROADMAP, ARCHITECTURE,
  THIRD_PARTY_NOTICES, `.gitignore`, issue and pull request templates, a CI workflow (never run),
  `docs/`, `tests/`, `examples/`, `assets/ATTRIBUTION.md`.
- **Design.** A distinct flat Swiss-poster direction: four inks, two bundled typefaces, a code-drawn
  pixel office, the newspaper metaphor carried through cards and endings. No default-theme UI, no
  placeholder screens. Long names, 80% and 90% interface sizes were seen to hold up.

## 5. Fixes made (commits in this folder)

| Commit | Defect | Severity | Fix and check |
|---|---|---|---|
| db4386e | D1. A save that passed the shape check could hold values the game cannot use; it loaded and the first week raised script errors (13 of 21 cases), or loaded broken. The manifest's "damaged or newer files refused" was overstated. | medium | `SaveCodec.range_problem()`; test `test_out_of_range_values_are_refused_with_a_reason`; probe: 21 of 21 refused; 9,728 game-written saves, none refused |
| 3abbee3 | D2. At speeds 2 and 3 a tab waits up to a second for its rebuild; HIRE was bound to the card's place in the list and could hire a different candidate; RAISE and REST were bound to a row index the same way. | medium | buttons find their person by identity; test `test_buttons_on_a_waiting_tab_act_on_the_person_shown` |
| 3abbee3, 0269342 | D5. CONTINUE on a damaged or newer autosave did nothing at all. | low | it opens the load screen with the reason; test `test_continue_with_a_damaged_autosave_says_why`; seen in a window |
| b90177d | D3. A company that reached week 260 got "Y6 W01" and "VOL. 6" on its final edition, "Y6 W01 STILL HERE AFTER FIVE YEARS" on its road, and a "Y6" chart tick. | low | dates capped at Y5 W52; test `test_dates_stay_inside_the_five_years`; seen in a window |
| 70a1334 | D4. `tools/lint.sh` failed in any working copy with scratch scripts under `captures/`. README said the menu shows "the last 30 finished companies"; it shows totals. | low | lint skips folders with a `.gdignore`; README corrected |
| 1e5877c | The first import can crash inside Godot (section 1). Not a defect of the game's code, so not fixed, but the README did not warn about it. | medium | README "Install" and "Tests and tools" say to run it again; the CI workflow retries it once |

Final runs on the fixed code:

| Command | Result |
|---|---|
| `"$GODOT" --headless --path . -s res://tests/run_tests.gd > tests/last-run.txt` | **73 passed, 0 failed, 1,177 checks, 22.5 s, exit 0**; no engine errors or warnings in the log |
| `GODOT="$GODOT" bash tools/lint.sh` | 52 scripts loaded, 0 failed, exit 0 |
| a fresh clone of b4462ff: import, tests, lint | import crashed (see section 1); tests 72 passed, 1 failed (fonts not imported); lint 52 loaded, 0 failed. Import run again: exit 0; tests **73 passed, 0 failed, 1,177 checks, exit 0** |
| a fresh clone of 1e5877c: import, tests, lint | import exit 0 at the first try, both `.fontdata` files written; tests **73 passed, 0 failed, 1,177 checks, 22.7 s, exit 0**; lint 52 loaded, 0 failed |

## 6. Open issues

| Severity | Issue |
|---|---|
| medium | The first `godot --headless --path . --import` of a fresh clone crashes inside Godot 4.5.1 about one time in three on this machine (7 of 20), at the builder's commit too, often before the fonts are imported; a second run finishes it. Cause not found (engine-side; it needs the project's committed font `.import` files to happen). Documented in the README; CI retries. |
| medium | No exported build: export templates are not installed, so nothing was exported; the game runs from source only. |
| medium | Not played by a person: all play was by tests, bots, the tour and the reviewer's scripted input. |
| low | Only Windows 11 was run; Linux and macOS are untested, and the CI workflow has never run. |
| low | Fullscreen, other window sizes, the music and SFX sliders, and how the sound actually sounds were not checked by the review either. |
| low | Rival headlines repeat: each kind of rival action has one line, so long games and the "story so far" show the same sentence several times. |
| low | Running the tests writes temporary files in the game's own user folder (`user://test_ui`, `user://saves/test_roundtrip.json`, both removed afterwards), and every run of Godot adds to its rotating logs there (`%APPDATA%\Godot\app_userdata\Ronin- Startup Wars\`). This is outside the project folder; nothing else outside it was written. |
| low | Known and documented by the builder: a long frame once a second at fast speeds with a big team (Team or News tab open); the developer tools market is harder (33 of 66 balanced wins against 56 and 57 of 67). |

## 7. Processes

Every Godot process the review started ran in the foreground and exited by itself. One shell command
(a stray `python3 --version` call) hung in the background and was stopped by its own task id; no
Godot or Python process of the review was left running (`tasklist` checked at the end). No process the
review did not start was touched.

## Wave 2 fixes (2026-12-25)

Fix agent, wave 2 (roles: Godot engineer, build engineer). Starting commit `65e7d91`; the fix is
commit `3706bd0`, and this record is the commit after it.

### What changed

- `project.godot`: `editor/import/use_multiple_threads=false`, in an `[editor]` section with a comment
  giving the counts below.
- `.gitignore`: `.godot-home/` (the workspace's isolation helper keeps Godot's settings, caches and
  `user://` there) and `/.wave2/` (scratch of the import trials).
- `tests/import_trials.sh` (new): repeats the first headless import on fresh clones, each with a new
  Godot home of its own, and reports crashes and incomplete imports.
- README: the install step says that the project imports on one thread, and why; the "again if it
  crashes" note on the test commands is gone (the fallback stays in the install step). CONTRIBUTING: a
  section on the isolation helper and the trials script.

### The first-import crash, measured

Each run: `git clone` of the repository into `.wave2/import-trials/<condition>/clone`; a new Godot home
(APPDATA, LOCALAPPDATA and the XDG folders pointed into the run's own folder, so no editor settings or
caches carry over); the clone's `project.godot` patched for the condition; then
`"$GODOT" --headless --path . --import` with a 300 s limit. "Used home": the new home is first filled
with a copy of a home after one import (Godot's `editor_settings-4.5.tres`, `debug.keystore` and the
3,033,680-byte `editor_doc_cache-4.5.res`), which stands for a machine where Godot has run before; the
wave-1 reviews tied the crash to that cache. The conditions were run interleaved, one run of each in
turn, at commit `65e7d91` (2026-12-25, 11:46 to 12:05 UTC).

| Condition | Runs | Crashed | Import incomplete | Seconds, mean (range) |
|---|---|---|---|---|
| threaded (as before), empty home | 12 | 0 | 0 | 5.4 (4.5 to 10.0) |
| one thread, empty home | 12 | 0 | 0 | 5.5 (4.3 to 11.5) |
| threaded (as before), used home | 12 | **5** (exit 139) | 2 | 4.4 (2.6 to 10.6) |
| one thread, used home | 12 | **0** | 0 | 3.8 (3.6 to 5.1) |

Two of the five crashes stopped at the first font (`reimport | Archivo-Variable.ttf`: no product
written, `.tmp` files left, no `uid_cache.bin`); three came after a complete import, on the way out (a
backtrace ending in "no debug info in PE/COFF executable"). 5 of 12 against 0 of 12 has a one-sided
Fisher exact p of 0.019; with Agent Arena's identical counts, 10 of 24 against 0 of 24, p = 0.0003. The
other six wave-1 projects (6 runs per condition) agree: across the five projects that imported on
threads, 14 of 42 threaded imports with a used home crashed; none of the 120 one-thread imports in all
eight projects did. The setting cost no measurable time. **The setting is kept.**

### Commands and results

| Command | Result |
|---|---|
| `bash tests/import_trials.sh 1 <condition>/<NN> [--threads=off] [--seed-home=<used home>]`, 48 runs | the table above; one line per run in `docs/import-trials-2026-12-25.txt` |
| `bash tests/import_trials.sh 3 termshot-used-home --seed-home=.wave2/seed-home` at `3706bd0` | 0 of 3 crashed, all complete (`docs/screenshots/wave2-import-trials.png`) |
| fresh clone of `3706bd0`, empty Godot home: `bash "$GODOT_ISO" --headless --path . --import` | exit 0, 6.0 s, no error lines |
| the same clone: `bash "$GODOT_ISO" --headless --path . -s res://tests/run_tests.gd` | **73 passed, 0 failed, 1,177 checks**, exit 0 |
| the same clone: `bash "$GODOT_ISO" --headless --path . --quit-after 600` (the main scene, headless) | exit 0, no error lines |
| working copy: `bash "$GODOT_ISO" --headless --path . -s res://tests/run_tests.gd > tests/last-run.txt` | **73 passed, 0 failed, 1,177 checks, 29.6 s**, exit 0 |

`$GODOT_ISO` is the workspace's isolation helper (see CONTRIBUTING); with plain `godot` these are the
README's commands. `tools/lint.sh` was not run again: no script changed. The trials script printed
Godot's version with `"$GODOT" --version` before it pointed `APPDATA` and `LOCALAPPDATA` at a run's own
home; a check with both pointed at empty folders showed that `--version` writes nothing there, and the
script now runs that call with a home of its own too.

### Still open

- The crash is inside Godot 4.5.1 and its cause was not found. One-thread import avoided it in every
  trial here, which does not prove that it cannot happen; the README keeps "run the import again" as
  the fallback.
- No exported build (no export templates). `builds/ronin-startup-wars/` holds a source archive of the
  final commit, with its SHA-256 and the command that made it.
- The other open issues of section 6 are unchanged.

### Processes

The import trials ran Godot itself, headless and one at a time, with `APPDATA`, `LOCALAPPDATA` and
the XDG folders pointed into each run's own folder under `.wave2/import-trials/` (what the isolation
helper does, with a new home for every run); each batch also printed the version with
`"$GODOT" --version`, which writes nothing (see above). The trials script now makes every call through
the helper when `$GODOT_ISO` is set. Every other Godot process of these fixes ran through the
isolation helper, headless, in the foreground or one at a time inside the check batches. The batches
were background shell jobs that ended by themselves; none was left running. One stray call of
`python` (the Windows Store stub, which waits for input) hung in a background task and was stopped by
its task id. No process this agent did not start was touched.

## Wave 2 fix verification (independent verifier, 2026-12-25)

An agent that did not write the fixes (roles: software QA engineer, defensive security reviewer,
release engineer) checked the wave-2 changes on 2026-12-25, 13:35 to 15:30 UTC, at commit `72bfb63`
(`git log 65e7d91..72bfb63`: `3706bd0` the fix (one-thread import), `7b827f7` and `72bfb63` the records). Scratch went to the git-ignored `.wave2/verify/` and was deleted
afterwards. Every Godot run went through the isolation helper (`$GODOT_ISO`), one at a time, headless except where a window is named; no Godot process of this run was left.

**Verdict: fixed and verified.** The import on one thread held in every trial, and the release archive is the final commit. Nothing found that the wave-2 record overstates.

### Tests

| Command | Result |
| --- | --- |
| working copy: `bash "$GODOT_ISO" --headless --path . --import`, then `bash "$GODOT_ISO" --headless --path . -s res://tests/run_tests.gd` (output in `tests/last-run.txt`) | import exit 0 in 8107 ms, no error lines; tests exit 0: **73 passed, 0 failed, 1,177 checks, 39.2 s** |
| `builds/ronin-startup-wars/ronin-startup-wars-source.zip` unzipped into an empty scratch folder (171 files), then the same two commands there with a new, empty Godot home | import exit 0 in 12,383 ms, no error lines; tests exit 0: **73 passed, 0 failed, 1,177 checks, 54.5 s** |

The counts are the ones the fix agent recorded.

### The first-import crash, measured again

`tests/import_trials.sh` with `$GODOT_ISO` set: each run a fresh `git clone` of `72bfb63` and a fresh
`RONIN_GODOT_HOME` for that run only, then `--headless --import` with a 300 s limit. The "used home"
was made by the verifier: one import of a fresh clone into a new home, keeping what the fix agent kept
(`editor_settings-4.5.tres`, `debug.keystore` and the 3,033,680-byte `editor_doc_cache-4.5.res`). One
line per run in [`docs/import-trials-verify-w2-2026-12-25.txt`](docs/import-trials-verify-w2-2026-12-25.txt).

| Condition | Command | Crashed | Import incomplete |
| --- | --- | --- | --- |
| as committed (one thread), empty home | `TRIALS_DIR=.wave2/verify/import-trials bash tests/import_trials.sh 4 verify-empty-home` | **0 of 4** | 0 |
| as committed (one thread), used home | `... 4 verify-used-home --seed-home=<used home>` | **0 of 4** | 0 |
| control: threads switched back on, used home | `... 6 control-threads-on --threads=on --seed-home=<used home>` | **3 of 6** (exit 139) | 2 (the third crash came after a complete import, on the way out) |

The control shows that the crash condition is still there on this machine, and the committed setting
avoided it in every run: 0 of 4 one-thread imports with the used home crashed (and 0 of 4 with an
empty home), against 3 of 6 threaded imports with the same used home, in line with the fix agent's figures. That does not prove the crash cannot happen on
one thread.

### Release files (`../../builds/ronin-startup-wars/`)

| Check | Result |
| --- | --- |
| `sha256sum -c SHA256SUMS.txt` | every file OK |
| built from the latest commit | `BUILD.txt` names `72bfb63`, the final commit (committed at 13:18 UTC; the archives' entries carry that commit time). `git archive --format=zip --prefix=ronin-startup-wars/ HEAD`, made again, gives an archive byte-identical to the one in `builds/` |
| licence files | `LICENSE`, `THIRD_PARTY_NOTICES.md`, `ASSETS_LICENSE.md` and `assets/ATTRIBUTION.md` inside the source archive (no executable: export templates are not installed, so no export was tried) |

### This record

The verifier's own changes (this section, `tests/last-run.txt`, the manifest and the files named
above) are committed in one commit on top of `72bfb63`. It changes records only, no product code,
test or asset (a script it adds is one of the verifier's probes, kept beside its output), so the
release files stay those of `72bfb63`, which this section checked; the source archive in `builds/`
is `git archive` of `72bfb63` and so does not contain this section. No release file was made again:
a verifier does not change release files.
