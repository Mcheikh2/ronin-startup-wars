# Ronin: Startup Wars

A management game about running a software company. You start as one developer at a kitchen
table. Over five in-game years you hire people with personalities, ship a product, keep the
servers up and the AI agents fed, raise money and fight three rival companies for the same
customers. Reach $10M in annual recurring revenue, or sell the company for enough, before the five
years are up. Run out of cash and it is over.

Version 0.1.0, made with Godot 4.5.1 in GDScript by RONIN Labs. The code is under the MIT licence;
the art, sound and writing are under CC BY 4.0.

![The board deck: ARR against the $10M goal, the founder's stake, MRR, customers, cash and market share against the rivals](docs/screenshots/08-board-deck.png)

*The board deck (key B), from a real run: seed 2276 in year 4, played by the game's own bot. Every
screenshot in this README is a frame of the running game; see
[docs/screenshots/README.md](docs/screenshots/README.md) for how they were made.*

## What it is

- **A weekly clock with a hard end.** A week passes every 1.2, 0.6 or 0.25 seconds, or one at a
  time. A run is 260 weeks. You win with $10M ARR, or with a sale in which your own stake is worth
  $30M (so every funding round's dilution counts). You lose when the cash goes below zero.
- **People, not resources.** Engineers, growth and support people, each with skill, a salary, what
  the market would pay them, morale, burnout and one of eight traits: the perfectionist who ships
  slowly and breaks nothing, the cowboy who deploys on Fridays, the mentor, the night owl, the prompt
  whisperer, the firefighter, the nine-to-fiver and the hype machine. Underpaid and burnt-out people
  leave, and rivals poach them by name.
- **A product with a cost for every shortcut.** You split engineering time between features, bug
  fixing, paying down technical debt and operations. Features write debt; debt slows everyone down
  and breeds bugs and production incidents; crunch buys speed with burnout.
- **AI agents with a bill.** Coding-agent seats come in three autonomy levels. They make engineers
  faster, write more debt, burn through a monthly token budget and occasionally cause chaos of
  their own.
- **Servers, customers, money.** Three customer segments (indie, teams, enterprise) with their own
  prices, churn, patience for bugs and server load; three server plans; a marketing budget and five
  campaigns; five office sizes from the kitchen table to the 31st floor; pre-seed to Series C.
- **Rivals who play too.** Three competitors run their own small simulation on the same market:
  they ship, cut prices, raise money, poach your customers and staff, and sometimes die and get
  replaced by a newcomer.
- **Event cards with a memory.** 40 newspaper-headline cards (37 random events plus term sheets,
  acquisition offers and outages). A choice can set off consequences weeks later, which arrive as
  follow-up headlines. Among them: an AI agent rewrites the production database layer overnight, a
  push to production at 4:55 on a Friday, a board member asking whether you have considered the
  blockchain, a "critical bug" caused by the customer's own browser extension, a coding agent that
  spends the month's token budget asking itself if it is sure, and a junior's wrong branch that
  becomes the most loved feature.
- **Seeds you can share.** The same seed and the same choices always give the same company, down to
  the last cent. This is tested.

## Why it exists

Players of the best-known games in this genre keep making the same complaints in reviews and forum
threads: the late game runs out of decisions, one strategy beats everything, and the game asks for
desk placement instead of choices. The small open-source startup sims that exist model competitors as
events rather than as players, and none publish balance data. Startup Wars is built around those
gaps:

| Complaint | What this game does |
|---|---|
| Nothing to decide once money stops being a problem | A five-year clock, two different ways to win, and costs that grow with the company: salaries, servers, token bills and incident risk. |
| One dominant strategy | Every lever has a price (see above). Bots playing four opposed strategies over 200 seeds give very different results, and the numbers are published in [docs/BALANCE.md](docs/BALANCE.md). |
| Competitors are just events | Rivals are simulated companies sharing your market. |
| Micromanagement | No desks to place. The decisions are hiring, the work split, policies, prices and money. |
| Menus that fight you | Esc always closes or pauses; event choices keep a fixed order and have number keys. |

## Who it is for

- People who like management games with fewer, weightier decisions and a clear ending.
- People who work in software and would like to laugh at their own job for an evening.
- Godot developers who want a readable, tested example of a deterministic simulation kept apart from
  its rendering: plain `RefCounted` classes over packed arrays, seeded randomness, exact saves, a
  headless test suite and a balance harness. See [ARCHITECTURE.md](ARCHITECTURE.md).

## Screenshots

| | |
|---|---|
| ![Main menu](docs/screenshots/01-main-menu.png) | ![New company setup with the day-one preview](docs/screenshots/02-new-company.png) |
| Main menu, with the founder drawn in code-made pixel art. | A new company: name, market, founder trait and seed, with a preview computed from the real start. |
| ![Year 1 at the kitchen table, product tab](docs/screenshots/04-early-game.png) | ![An event card styled as a newspaper front page](docs/screenshots/05-event-card.png) |
| Year 1: v1.0 shipped, 57 customers, the product tab. | An event card: the cowboy founder pushes to production on a Friday. |
| ![Year 4 in the old print works, team tab](docs/screenshots/06-later-game-team.png) | ![The final edition after reaching $10M ARR](docs/screenshots/11-final-edition.png) |
| Year 4: 28 people, AI agent robots, burnout clouds, the team tab. | The final edition: the company reached $10M ARR in week 252. |

All eleven screenshots, with what each shows and the exact command, are listed in
[docs/screenshots/README.md](docs/screenshots/README.md).

## Install

1. Install **Godot 4.5.1**, the standard build (the .NET build is not needed), from the
   [Godot 4.5.1 release](https://github.com/godotengine/godot/releases/tag/4.5.1-stable).
2. Get this repository (clone it or download it as an archive).
3. Import the project once, from the project folder, before the first launch or test run:

   ```sh
   godot --headless --path . --import
   ```

   The project imports on one thread (`editor/import/use_multiple_threads=false` in `project.godot`).
   With Godot's default threaded import, this first import crashed on the build machine (Windows 11,
   Godot 4.5.1) in 5 of 12 fresh clones once Godot had run there before (exit code 139, some while
   importing the first font); on one thread none of 12 crashed. See [VERIFICATION.md](VERIFICATION.md),
   "Wave 2 fixes". Should an import still stop early, run the same command again: if the tests report
   that a font's `.fontdata` cannot be opened, the import was cut short.

`godot` stands for the Godot 4.5.1 executable on your system (on Windows, for example,
`Godot_v4.5.1-stable_win64.exe`). Nothing else is needed: no accounts, no network, no other
packages. There are no prebuilt downloads; see [Known limitations](#known-limitations).

## Launch

```sh
godot --path .
```

Or open `project.godot` in the Godot 4.5.1 editor and press F5. Useful standard Godot options:
`--resolution 1600x900`, `--fullscreen`.

## How to play

Start a **new company**: pick a name (or shuffle one), a market (developer tools, vertical SaaS or an
AI platform, each with its own starting cash, buyers, prices and investors), the founder's trait
and a seed. The first weeks come with six short memos "from future you" that point at the parts of
the screen; they can be switched off in the settings.

The clock is paused at the start. Set the work split, press **+1 week** or start the clock, and ship
the first version once enough features are ready (L). From then on: hire before the work piles up,
keep an eye on bugs, debt and runway, answer the event cards, and raise money before the bank
account forces you to. The board deck (B) shows the whole company on one page.

| Key | Action |
|---|---|
| Space | Start or pause the clock |
| N or . | Play exactly one week |
| = or + or ] / - or [ | Faster / slower (the numpad + and - work too) |
| 1 to 7 | Tabs: company, product, team, market, money, ops, news |
| 1, 2, 3 | Choose on an open event card |
| L | Launch the ready features |
| B | Board deck |
| F5 / F9 | Quick save / quick load (slot 1) |
| Esc | Pause menu; closes any open panel |
| F1 or H | Controls and a one-page summary of the rules |
| Enter | Next tutorial memo; confirm |

Everything can also be done with the mouse: the clock, tabs, launch, board deck and menu all have
on-screen buttons, and each button shows its key on its face or in its tooltip.

## Configuration

All player files live in Godot's user data folder for this game. On Windows that is
`%APPDATA%\Godot\app_userdata\Ronin- Startup Wars\` (checked on the build machine); on Linux and
macOS Godot uses `~/.local/share/godot/app_userdata/` and
`~/Library/Application Support/Godot/app_userdata/` (not checked).

| File | What it holds |
|---|---|
| `settings.cfg` | Settings, written from the settings screen. `[audio]` master, music and sfx volume (0 to 1); `[display]` window_mode (0 windowed, 1 fullscreen, 2 exclusive fullscreen), resolution, ui_scale (0.8, 0.9 or 1.0); `[game]` tutorial and autosave (true or false). Out-of-range values are clamped when read. |
| `saves/slot_1.json` to `slot_3.json`, `saves/autosave.json` | Saved companies: versioned JSON (format tag, version number, readable state and an exact copy of every number). The autosave is written every 13 weeks and whenever you leave a game, if autosave is on. |
| `records.json` | Totals across every finished company (founded, won, best ARR, fastest win) and the last 30 results. The main menu shows companies founded, wins and best ARR; the per-company list is kept in the file but not shown in the game yet. |
| `capture/` | Only used by the screenshot tour, so its runs never touch your own files. |

The interface comes in three sizes, 80%, 90% and 100%; every screen is tested at each of them.

## Platforms and requirements

| | |
|---|---|
| Tested | Windows 11 Pro (build 26300), Godot 4.5.1 stable, 64-bit. |
| Should work, not tested | Linux and macOS with Godot 4.5.1. The project uses no platform-specific code. |
| Graphics | Godot's Compatibility renderer: a GPU with OpenGL 3.3. |
| Screen | Made for 16:9 at 1600 x 900. Window sizes from 1280 x 720 to 2560 x 1440 and fullscreen can be chosen in the settings; so far only a 1600 x 900 window has been run. |
| Measured performance | On the build machine (Ryzen 9 7900X, RTX 5070 Ti, shared with other work) a weekly tick took 0.27 to 0.38 ms on average over five runs, and a median frame of the busy late-game screen about 1 ms (p99 3 to 7 ms). Method and every run: [docs/PERFORMANCE.md](docs/PERFORMANCE.md). |

## Tests and tools

```sh
godot --headless --path . --import                        # once, after cloning (see Install)
godot --headless --path . -s res://tests/run_tests.gd     # all tests; exit code 1 on any failure
godot --headless --path . -s res://tests/run_tests.gd -- --only=test_save_load   # one suite
GODOT=godot bash tools/lint.sh                            # every script with analyzer warnings as errors
```

The suites cover the economy's rules, every event card and its choices, determinism, the exact save
round trip and damaged saves, bot play over many seeds, and the real screens driven by clicks,
keys and the input map (including every screen at every interface size). Any engine error or
warning during a test fails it. The last run's output is in [tests/last-run.txt](tests/last-run.txt).

The tests keep the files they write (settings, records, save slots) in a new folder under `.scratch/`
in the project, which the run deletes when it ends; the benchmarks do the same. They never touch the
game's user folder, where your own settings and saves are: the runner lists that folder before and
after the run, and fails the run if anything in it was added, changed or removed. Godot itself still
writes its log to the user folder's `logs/` on every run, as it does when you play. To keep a test run
out of the user folder altogether, give Godot an absolute path for its log, for example
`godot --headless --path . --log-file "/tmp/startup-wars-tests.log" -s res://tests/run_tests.gd`
(a relative path makes Godot create that folder inside the user folder). Give the tests another
scratch place with `-- --scratch=<absolute folder>`.

| Tool | Command |
|---|---|
| Balance report | `godot --headless --path . -s res://tools/balance.gd -- --seeds=200 --out=docs/BALANCE.md` |
| Benchmarks | `godot --headless --path . -s res://tools/bench.gd -- --sim` (also `--tabs`, and `--frames` in a window) |
| One game, quarter by quarter | `godot --headless --path . -s res://tools/trace.gd -- --seed=7 --policy=balanced` |
| Screenshot tour | `godot --path . --resolution 1600x900 -- --ronin-shots=<absolute folder>` |

[examples/](examples/) has an extra event card in the game's format and how to try it.

## Known limitations

- **No prebuilt release.** Godot's export templates were not installed on the build machine, so no
  executable was exported. The game runs from source with Godot 4.5.1.
- **Tested on Windows only.** Linux and macOS have not been tried.
- **Interface sizes stop at 100%.** The screens are laid out for a 1600 x 900 canvas; larger sizes
  would need a responsive layout.
- **A short hitch at the fastest speeds with a big company.** With the team or news tab open, the
  tab is rebuilt once a second, which can take one frame of roughly 90 to 240 ms
  ([docs/PERFORMANCE.md](docs/PERFORMANCE.md)).
- **English only.**
- **The developer tools market is the hardest.** The balanced bot wins 33 of 66 games there against
  56 and 57 of 67 in the other two markets ([docs/BALANCE.md](docs/BALANCE.md)).
- **Sound has not been judged by ear.** Effects and the music loop are synthesised at start and play
  without errors in the tests and capture runs, but nobody has listened to them critically yet.
- **The CI workflow has never run.** [.github/workflows/ci.yml](.github/workflows/ci.yml) is written
  for GitHub Actions but this repository has not been pushed anywhere.

## Contributing

Bug reports, balance findings with a seed, new event cards and fixes are welcome. Read
[CONTRIBUTING.md](CONTRIBUTING.md) first: it explains how to run the tests, the rules the simulation
follows (one RNG, no node per entity, the UI never changes the company directly) and how to add an
event card. Everyone taking part follows the [Code of Conduct](CODE_OF_CONDUCT.md). Security issues:
see [SECURITY.md](SECURITY.md).

Also in this repository: [ARCHITECTURE.md](ARCHITECTURE.md), [ROADMAP.md](ROADMAP.md),
[CHANGELOG.md](CHANGELOG.md), [docs/DECISIONS.md](docs/DECISIONS.md) (why things are the way they are)
and [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

## Licence

- Code (every `.gd` file, the project files, tests and tools): [MIT](LICENSE).
- Original art, sound, writing and screenshots: [CC BY 4.0](ASSETS_LICENSE.md); every asset is listed
  in [assets/ATTRIBUTION.md](assets/ATTRIBUTION.md).
- The two bundled fonts, Archivo and Space Grotesk, are under the SIL Open Font License 1.1; their
  licence files are in `assets/fonts/` and they are credited in
  [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
