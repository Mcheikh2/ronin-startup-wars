# Screenshots

Every image here is a real frame of the running game. The eleven numbered ones were saved by the
in-engine capture addon (`addons/ronin_capture/ronin_capture.gd`) while `src/game/tour.gd` played a
company through the same functions and key bindings a player uses; the five `review-*.png` ones were
saved by the reviewer's scripts the same way the addon saves a frame (the window's viewport texture,
read after `RenderingServer.frame_post_draw`; see the last section). Nothing is drawn or edited
afterwards.

All eleven were produced by one run on 2026-12-25 (Windows 11, Godot 4.5.1, window 1600 x 900):

```sh
godot --path . --resolution 1600x900 -- --ronin-shots="<absolute path to>/docs/screenshots"
```

The exact command on the build machine was:

```sh
"$GODOT" --path . --resolution 1600x900 -- --ronin-shots="E:/MCHEIKH - WORKSPACE/ronin-apps/games/ronin-startup-wars/docs/screenshots"
```

with `$GODOT` set to `Godot_v4.5.1-stable_win64_console.exe`. The run took about 11 seconds and printed:

```
[tour] seed 2276 ended in week 252: ARR target reached, ARR 10018038
[tour] every week matched the same seed played headless by the bot
[ronin-capture] tour finished, 11 shot(s)
```

The second line is a check, not decoration: while the tour plays, a second copy of the company runs
headless with the same seed and bot, and the tour compares the two state hashes every week. The
screens never change the simulation, so the screenshots show exactly what a headless run of seed 2276
computes. A capture run keeps its settings, records and saves in `user://capture/` (emptied at the
start) and ignores the real mouse, so every run looks the same and the player's own files are not
touched.

The tour plays "Pocket Lint Labs" in the Developer tools market with a Cowboy founder, seed 2276, the
balanced bot making the decisions (`src/sim/autoplayer.gd`).

| File | What it shows |
|---|---|
| `01-main-menu.png` | Main menu: the poster title, the founder at the kitchen table in code-drawn pixel art, the numbered menu. "No companies founded yet" because a capture run starts with empty records. |
| `02-new-company.png` | New company: name, market (each with its real starting cash, buyers, prices and investor climate), founder trait and seed. The "day one" card is computed by starting the same company: it shows the founder, cash and rivals this seed makes. |
| `03-tutorial-memo.png` | Week one, first of six tutorial memos ("from future you"), pointing at the clock controls. The game does not move while a memo is open. |
| `04-early-game.png` | Year 1, week 19, still at the kitchen table: v1.0 shipped in week 12, 57 customers, the product tab with quality, code health, open bugs, technical debt and the fit with each customer segment. |
| `05-event-card.png` | Year 1, week 35: an event card as a newspaper front page. The founder, a cowboy, pushes to production at 4:55 on a Friday. Three numbered choices; the second has consequences that arrive weeks later. |
| `06-later-game-team.png` | Year 4, week 15 in the old print works: 28 people, AI agent robots at some desks, two burnout rain clouds, an incident and a customer popup. The team tab: skill, morale and burnout, salaries against what each person wants, raise, rest and let go. |
| `07-market-and-rivals.png` | The same week, market tab: customers per segment with this week's won and lost, churn and price; the marketing budget and campaigns; the rivals start below. |
| `08-board-deck.png` | The board deck (key B), the signature screen: ARR against the $10M goal, the founder's stake if sold today, MRR with launch ticks, customers by segment, cash, market share against the three rivals, and the latest headlines. |
| `09-pause-menu.png` | Esc pauses the company: resume, save, load, settings, controls, quit to menu or desktop (both autosave first). |
| `10-settings.png` | Settings, opened from the pause menu: volumes, window mode, window size, interface size, tutorial memos, autosave. In a capture run display changes are shown but not applied. |
| `11-final-edition.png` | The final edition: in week 252 the company passes $10M ARR. The verdict, the road there (founding, first launch, moves and rounds), the figures, two headlines from the run and MRR week by week. |

Every PNG was checked after the run: seven were opened and looked at, and the other four (01, 02,
08, 11) are pixel-for-pixel identical to frames of the previous capture run that were opened. None is
blank, black or half drawn. Earlier capture runs, and what was changed after looking at them, are
described in `docs/DECISIONS.md` (section "Art direction passes").

After the last code change (the save loader, the event-file check, tests and tools; not the screens) the same
command was run once more into a scratch folder. It printed the same three lines, and the eleven
frames were compared with these by pixel: 01, 02, 08 and 11 are identical, and the other seven differ
only where the screen moves in real time (the scrolling news ticker, the office animation, and in 05
the card one pixel further into its slide-in).

## Review screenshots (verify agent, wave 1, 2026-12-25)

The eleven numbered frames still show the current build. After the review fixes the tour command above
was run once more into a scratch folder (`captures/review/tour-after/`): it printed the same three lines
(seed 2276, week 252, ARR 10018038; every week matched the headless copy), 01, 02, 08 and 11 came out
byte-identical to the files here, and the other seven differ only in what moves in real time (06 was
compared by eye).

Five more real frames, captured by the reviewer after the review fixes (commit `0269342` and later),
on the same machine (Windows 11, Godot 4.5.1 console build, NVIDIA GeForce RTX 5070 Ti, OpenGL 3.3
Compatibility renderer), window 1600 x 900. Each was opened and looked at. The scripts that made them
are in `tools/review/` (a folder Godot does not import, so lint and the tests do not load them).

Three come from `tools/review/review_shots.gd`. It looks for the first seed whose balanced-bot company
is still trading at week 260 (seed 1, Vertical SaaS, Cowboy founder), plays it week by week through the
controller (`main.advance_week()`, cards answered through the game screen; the bot takes the decisions
on the company directly, as the tour does), then goes back to the menu, damages the autosave by hand
(office tier 9) and clicks CONTINUE with a real mouse event. Command, run from the project folder:

```sh
"$GODOT" --path . --resolution 1600x900 -s res://tools/review/review_shots.gd -- --out="E:/MCHEIKH - WORKSPACE/ronin-apps/games/ronin-startup-wars/captures/review/shots4"
```

It printed `seed with a five-year company: 1`, `left the loop at week 260, screen 3, outcome Five years
up, ARR 9852949` and `engine errors and warnings during the run: 0`; the three PNGs were copied here.

Two come from `tools/review/review_play.gd`, a whole game driven only by key and mouse events pushed
through `Input` (the setup typed, the clock and tabs by key; a hire, a pay raise, an office move and
three funding pitches, two of them raised, by mouse click; cards by number key; F5 and F9), with the
interface switched to 90% in the settings at week 30 by a click and the arrow keys. Card choices are the
ones the balanced bot would pick; the other decisions follow a few simple rules in the script. Command:

```sh
"$GODOT" --path . --resolution 1600x900 -s res://tools/review/review_play.gd -- --out="E:/MCHEIKH - WORKSPACE/ronin-apps/games/ronin-startup-wars/captures/review/play2"
```

`game-at-90-percent.png` and `final-edition.png` from that folder were copied here under the names below.

| File | What it shows |
|---|---|
| `review-team-week-182.png` | Seed 1 in Y4 W27 (week 182), the old print works, 21 of 32 desks: the team tab with the founder (paid in equity) and the RAISE, REST and LET GO buttons this review changed to act on the person shown. |
| `review-final-edition-year-five.png` | The same company at week 260, five years up without a win at $9.85M ARR: the final edition now reads VOL. 5 / NO. 260 and Y5 W52 (it read VOL. 6 and Y6 W01 before the review), the road ends "Y5 W52 STILL HERE AFTER FIVE YEARS", and the chart has no sixth-year tick. |
| `review-continue-damaged-autosave.png` | The main menu after that game, with the autosave damaged by hand: CONTINUE now opens the load screen and says "Could not continue. The save is damaged: 'office_tier' is out of range" (before the review the button did nothing, and a save like this loaded and raised script errors). |
| `review-playtest-90-percent.png` | The real-input playtest, Review Rig Ltd (seed 31337, AI platform, Night owl founder) in Y1 W31 at the 90% interface size, just after v1.4 shipped: the company tab with goals, last week's money and the next office. |
| `review-playtest-bankrupt.png` | The same playtest at its end: bankrupt in Y2 W51 (week 102) after moving into the co-working corner with two people. A naive human strategy losing is the expected result here, not a defect. |

## Wave 2: first imports of fresh clones (terminal capture)

| File | What it shows |
|---|---|
| `wave2-import-trials.png` | `tests/import_trials.sh` at commit `3706bd0`: three fresh clones, each imported headless with a new Godot home seeded from a used one (the state in which 5 of 12 imports on Godot's default threads crashed); with the committed one-thread setting none crashed, and every import was complete (3 sources, all products written, no `.tmp` left, class and uid caches written). |

Command, from the project folder with `tools/env.sh` sourced and `GODOT` exported. `.wave2/seed-home`
was a copy of a Godot home after one import (`editor_settings-4.5.tres`, `keystores/debug.keystore` and
the `editor_doc_cache-4.5.res` documentation cache); it was deleted with the rest of the wave-2 scratch.

```sh
node "$RONIN_ROOT/tools/termshot.mjs" --out docs/screenshots/wave2-import-trials.png --cwd . --title "Fresh-clone first imports with a used Godot home, as committed (one thread)" -- bash tests/import_trials.sh 3 termshot-used-home --seed-home=.wave2/seed-home
```
