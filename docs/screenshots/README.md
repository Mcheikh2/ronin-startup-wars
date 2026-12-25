# Screenshots

Every image here is a real frame of the running game, saved by the in-engine capture addon
(`addons/ronin_capture/ronin_capture.gd`) while `src/game/tour.gd` played a company through the same
functions and key bindings a player uses. Nothing is drawn or edited afterwards.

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
