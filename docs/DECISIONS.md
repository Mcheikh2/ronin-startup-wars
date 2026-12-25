# Decisions

Choices made while building the game, with the reason for each. Newest reasoning wins: where a later
decision replaced an earlier one, the entry says so.

## Engine and code

- **Godot 4.5.1, GDScript only, Compatibility renderer.** The game is flat 2D; the OpenGL renderer runs
  on older GPUs and in more places than Forward+ would.
- **`preload` constants, no `class_name`.** Scripts refer to each other through `const X := preload(...)`.
  This avoids depending on the global class cache in headless `-s` runs and keeps names from shadowing
  engine classes.
- **Screens hold the controller untyped (`var main`).** Main preloads every screen; a typed reference back
  would be a preload cycle.
- **Simulation in plain `RefCounted` classes over typed packed arrays.** Staff, rivals and the history
  series are parallel `Packed*Array`s, one index per entity; there is no node per person. The UI reads the
  simulation and calls its public actions, and never changes it any other way (a test plays the same seed
  with and without the screens and compares state hashes).
- **One picture for the office.** `OfficeView` composes the whole room, people, desks and props into one
  `Image` per animation frame and draws it scaled with nearest filtering. Pixel art is drawn from code in
  `src/ui/pixel_art.gd`; there are no image files to license or lose.
- **Sound synthesised at start.** `src/audio/synth.gd` builds every effect and the music loop into
  `AudioStreamWAV` buffers. Players are stopped before they are freed, because freeing a playing stream
  leaked a playback object at exit now and then.

## Economy

- **Weekly ticks over five years (260 weeks).** A week is the right grain for salaries, launches and churn,
  and gives about 260 decision points without a late game that drags.
- **Two ways to win, one way to lose.** $10M ARR, or a sale in which the founder's own stake is worth
  $30M (so dilution from every round matters); cash below zero is bankruptcy. Five years without either is
  its own ending ("still here").
- **Three markets, three segments.** Indie, Teams and Enterprise differ in price sensitivity, churn, bug
  tolerance, server load and how many shipped features they need before they buy at all.
- **Every lever has a price.** Features write technical debt; debt slows engineers and raises bugs and
  incidents; crunch buys output with burnout; AI agents buy output with tokens, debt and chaos; lean
  servers save money until a launch spike. This is what keeps a single dominant strategy from forming.
- **Rivals run their own small simulation** on the same market pool, so their launches, prices and
  funding change your acquisition and churn.
- **Event cards are data** (`data/events.json`, validated by a test). A choice can schedule consequences
  for later weeks with a delay range and weighted outcomes; they arrive as follow-up headlines.
- **People leave.** Added after the first screenshot review, where every finished run said "people who
  left: 0". A small base rate (0.08% a week), more when paid below what the market offers (up to +0.6% a
  week), much more when unhappy or burnt out; rivals poach people by name. Measured in a test: 21 of 40
  underpaid hires leave within a year, 3 of 40 fairly paid ones. The founder never quits.
- **Balance is measured, not asserted.** `tools/balance.gd` plays every policy over many seeds and writes
  the real distribution to `docs/BALANCE.md`. The aim: random play always loses, careless strategies
  usually lose, a sensible plan wins most of the time but not always. With 200 seeds: balanced 73%,
  aggressive 9%, frugal 12%, random 0%.

## Determinism and saves

- **One simulation RNG, seeded from the game seed.** Names, candidates, rivals, events and outcomes all
  draw from it, in a fixed order. Bots have their own RNG. The UI draws from neither (an office popup
  that used the global `randf_range` was changed).
- **`state_hash()`** is the SHA-256 of the full-precision, key-sorted JSON of the state. Tests compare it
  across replays, save round trips and the UI-versus-headless check.
- **Versioned JSON saves with an exact block.** Godot's JSON parser does not return every float bit for
  bit, so the save also carries every float as base64 float64; a loaded game hashes exactly like the
  saved one. The envelope has a format tag and a version number.
- **A save's shape is checked before it is used.** Added during the security write-up: a file with the
  right header but a missing field or a wrong kind of value would have failed somewhere in play. The
  loader now compares the state with a freshly started company (every field, the same kind of value,
  equal-length parallel arrays) and refuses a damaged file with the field named. The cost is starting
  one throwaway company per load.

## Testing

- **Own headless runner** (`tests/run_tests.gd`): exit code 1 on any failure, a watchdog per test, and a
  Godot 4.5 `Logger` (`OS.add_logger`) that turns any engine error or warning during a test into a
  failure. This caught a chart triangulation error and an audio leak that plain asserts would not.
- **The exit code was checked, not assumed.** A throwaway suite with one failing check and one
  `push_error` made the runner report both tests as failed and exit with code 1.
- **Strict analyzer pass** (`tools/lint.sh`): headless `-s` runs do not print analyzer warnings, so the
  script raises every default warning to an error for one load of every script, then removes the
  override.
- **UI tests drive the real controller** with button signals and the input map, with settings, records
  and saves redirected to `user://test_ui/`. One test also sends real mouse clicks (pushed into the
  viewport, which finds the button under the pointer) and real key events (through `Input`), so the
  claim "keyboard and mouse" is covered end to end, not only through the input map.
- **The example event card is played, not only validated.** The test adds it to the deck for the
  duration of the test and plays each choice through the simulation, and it still passes after a
  modder copies the card into `data/events.json` (tried).
- **Layout is measured.** Tests walk the visible controls and check their real rectangles against the
  canvas and the tab column. An early version measured minimum sizes and missed real overflows; a probe
  label proved it, and the check was rewritten.

## Interface

- **A fixed 610 px tab column that never scrolls sideways.** Content that is too wide would be clipped,
  and the tests fail before that can ship.
- **Interface sizes 80%, 90% and 100% only.** The screens are composed for a 1600 x 900 canvas; 110% and
  125% shrink the canvas below that, and a probe showed the game screen, the menu, the event card and the
  board deck spilling off screen. Smaller sizes give more room and work. Every screen is tested at every
  offered size in a 16:9 window. A responsive layout for larger sizes is on the roadmap.
- **Charts fill with quads**, not `draw_colored_polygon`, which failed to triangulate flat or crossing
  data.
- **The setup preview is exact.** It runs the real `new_game` on a throwaway company, so the founder,
  cash and rivals it shows are the ones the seed will make (tested).
- **The final edition's timeline comes from the news log**, so the save format did not change.
- **The fast clock rebuilds the open tab at most once a second** (see `docs/PERFORMANCE.md`).

## Capture

- **The tour plays the real game** through the same functions and key bindings a player uses, and checks
  itself: a shadow copy of the company runs headless with the same seed and bot, and the state hashes
  must match every week.
- **A capture run is isolated.** It uses `user://capture/` for settings, records and saves (emptied at the
  start), so the player's files are never read or written and every run looks the same, and it ignores
  the real mouse, which had left a tooltip in two screenshots.
- **Key taps wait a frame after a screenshot.** A tap sent in the same frame as a capture was lost; the
  first tour run stalled and drifted from the headless copy because of it.

## Art direction passes

The screenshots were reviewed as an art director would, four times:

1. First windowed run: the tour stalled after shot 10 and drifted from the headless copy (lost taps, and
   a card and a memo open at once). Fixed in the tour and its settling loop.
2. Second run: the menu's columns collapsed (anchors set without pushing the opposite side), the market
   tab widened the whole screen, the board deck's legend sat on the percentages, the pixel "$" read as
   "S", the setup screen had an empty column, the verdict block was mostly empty, a loft sign hid under
   the name plate, and nobody ever left the company. All fixed; attrition added.
3. Third run: a menu subtitle ran under its label, the credits wrapped mid-phrase, a tooltip from the real
   mouse showed over the pause menu, the kitchen server read as a black slab, burnout clouds read as
   floating hats, the share bars bunched at the top, the timeline skipped years and a story appeared
   twice. All fixed.
4. Fourth run: no further changes; the final run in `docs/screenshots/` was made from the committed code.

## Repository

- **`docs/` is ignored by Godot** (`docs/.gdignore`), so the screenshots are not imported as game
  textures and would not end up in an export.
- **`tools/trace.gd` takes a founder trait and a company name**, so the screenshot tour's company can be
  replayed headless with one command (`examples/README.md`).

## Release

- **No exported builds.** Godot export templates are not installed on the build machine, so no official
  export was attempted. The game runs from source with Godot 4.5.1 (`godot --path .`).

## Review (verify agent, wave 1, 2026-12-25)

Decisions taken by the independent reviewer while fixing what the review found. `VERIFICATION.md` has
the evidence for each.

- **A save is checked for range, not only for shape.** `SaveCodec.range_problem()` refuses a file whose
  values pick from the game's fixed tables out of range (market, office, prices, traits, roles, rival
  styles, campaigns, event cards, scheduled choices and follow-ups), whose history series disagree in
  length, whose split gives the engineers nothing to do, or whose staff has lost the founder. The
  alternative, clamping bad values on load, was rejected: it would turn a damaged file into a different
  company without saying so. The check was run against 9,728 saves written by the game itself (120
  bot-played companies) and refused none of them.
- **Buttons on a tab that is waiting for its rebuild act on the person shown.** The once-a-second tab
  rebuild at the fast speeds stays (it is what keeps the frame time down, `docs/PERFORMANCE.md`); the
  buttons stopped trusting list positions instead. HIRE looks the candidate up by name and looks, RAISE
  and REST by uid, as LET GO already did. Rebuilding the tab after every week was rejected because it
  brings back the hitch the throttle removed.
- **Week 260 is shown as Y5 W52.** The clock stops at the end of year five, so the date, the volume number
  and the chart never show a sixth year. The simulation's `year()` is unchanged; only what is shown is
  capped (`Fmt.date`, `Fmt.year_of`).
- **CONTINUE explains a failed load.** It opens the load screen with the reason, rather than staying on
  the menu with a toast the menu does not have.
- **The five-year goal is read as "by the end of year five".** The brief says "before year 5"; the
  builder chose 260 weeks, and the help screen and the goals panel say "before the end of year five".
  The menu tagline keeps the brief's words. Kept as built: changing the length of a run would change
  every balance figure, and the in-game wording is exact.
- **Lint ignores folders with a `.gdignore`.** Scratch copies and probes under `captures/` broke
  `tools/lint.sh` for anyone who kept them. The reviewer's own probes are committed in `tools/review/`,
  which has a `.gdignore`: they are run with `-s` and are not part of the game, the lint or the tests.
- **Not changed:** the rival headlines repeat (one line per kind of rival action; variants must be
  picked without drawing from the game's random stream, or every seed would play differently, so this is
  left to the builder), letting someone go costs the rest of the team 6 morale where a resignation costs
  3 (it reads as intended, "the team takes it badly"), and the balance figures.

## Wave 2 fixes (2026-12-25)

- **The project imports on one thread.** Twelve fresh-clone imports per condition, each with a new
  Godot home: the default threaded import crashed (exit 139) in 5 of 12 when the home held a copy of
  a used one (editor settings and the editor documentation cache), and in 0 of 12 with an empty home;
  with `editor/import/use_multiple_threads=false`, 0 of 12 in either case, at no measurable cost in
  import time (`VERIFICATION.md`, "Wave 2 fixes"). The setting is committed; README keeps "run it
  again" as a fallback, since the engine's fault itself was not found.
- **Trials use a seeded home, not the machine's own.** The wave-1 reviews tied the crash to Godot's
  documentation cache from earlier runs. Copying one used home into each run's new home reproduces
  that state without touching the machine's own Godot folders, and keeps runs independent of each
  other. Conditions were interleaved run by run so that machine load hit them alike.
- **Users read plain `godot`; contributors on the build machine use the isolation helper.** README
  shows plain `godot` commands; CONTRIBUTING describes `tools/godot-iso.sh` and its `.godot-home/`,
  which git ignores.
- **The release folder holds a source archive.** Export templates are not installed, so the only
  artifact that can be built from the committed source is a `git archive` of the final commit;
  `builds/ronin-startup-wars/` has it with `SHA256SUMS.txt` and `BUILD.txt`.
