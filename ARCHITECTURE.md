# Architecture

Ronin: Startup Wars is a Godot 4.5.1 project written only in GDScript. It has two halves that know
very little about each other:

- **The simulation** (`src/sim/`): plain `RefCounted` classes that hold the whole company and its
  market in numbers and packed arrays, and advance it one week at a time. No nodes, no rendering,
  no global randomness. It runs the same with or without a window, which is how the tests, the bots
  and the balance harness use it.
- **The game** (`src/game/`, `src/ui/`, `src/audio/`): a controller node, screens built from
  controls, an office drawn as pixel art from code, and synthesised sound. It reads the simulation
  and calls its public actions. It never changes the simulation in any other way, and it never
  draws from the simulation's random numbers.

That split is the most important rule in the code base. A test plays the same seed with and without
the screens and compares the two companies' state hashes; the screenshot tour checks the same thing
every week while it plays.

```mermaid
flowchart LR
    subgraph game[Game: nodes]
        Main[main.gd<br/>controller, clock, keys]
        Screens[menu, setup, game,<br/>end screens]
        Overlays[cards, board deck, pause,<br/>settings, slots, help]
        Office[office_view.gd<br/>pixel_art.gd]
        Audio[audio.gd, synth.gd]
        Settings[settings.gd<br/>user://settings.cfg]
        Records[records.gd<br/>user://records.json]
        Tour[tour.gd + RoninCapture]
    end
    subgraph sim[Simulation: RefCounted]
        Company[company_sim.gd]
        Staff[staff.gd]
        Rivals[rivals.gd]
        Deck[event_deck.gd<br/>data/events.json]
        Tuning[tuning.gd]
        Names[names.gd]
        Save[save_codec.gd<br/>user://saves/]
        Bot[autoplayer.gd]
    end
    Main --> Screens
    Main --> Overlays
    Screens --> Office
    Main --> Audio
    Main --> Settings
    Main --> Records
    Main -- public actions, tick --> Company
    Screens -- read state --> Company
    Company --> Staff
    Company --> Rivals
    Company --> Deck
    Company --> Names
    Company --> Tuning
    Main --> Save
    Save --> Company
    Bot -- public actions --> Company
    Tour --> Main
    Tour --> Bot
```

## Folders

| Folder | What is in it |
|---|---|
| `src/sim/` | The simulation, the event deck, the save format, the bots and every tunable number (`tuning.gd`). |
| `src/game/` | `main.gd` (the controller and the only scene's script), settings, records and the screenshot tour. |
| `src/ui/` | Screens, overlays, the theme, charts, fonts, the palette and the pixel art. |
| `src/audio/` | Sound effects and the music loop, synthesised at start. |
| `data/` | `events.json`: the 40 event cards. |
| `scenes/` | `main.tscn`: one node with `main.gd`. Everything else is built in code. |
| `addons/ronin_capture/` | The studio's in-engine screenshot helper (autoload, idle unless asked). |
| `tests/` | The headless test runner and six suites. |
| `tools/` | Balance harness, benchmarks, a one-game trace, a tour-seed finder, a strict analyzer pass. |
| `docs/` | Balance and performance reports, decisions, screenshots. Ignored by Godot (`docs/.gdignore`). |
| `examples/` | An extra event card in the game's format. |

Scripts refer to each other with `const X := preload("res://...")`. There is no `class_name`, so
nothing depends on Godot's global class cache, which headless `-s` runs do not always have.

## The simulation

### State

`CompanySim` holds the company as plain fields (cash, week, features, debt, bugs, reputation,
servers, token use, ownership, and so on) and a few groups stored as **parallel packed arrays**, one
index per entity:

- `Staff` (`staff.gd`): ids, names, roles, traits, skill, salary, expected salary, morale, burnout,
  tenure, leave, looks, agent seat. Used twice: the team and the current job candidates.
- `Rivals` (`rivals.gd`): three companies with features, velocity, quality, reputation, cash,
  marketing, prices and customers per segment.
- History series (`hist_cash`, `hist_mrr`, `hist_cust`, ...): one value per week, for the charts and
  the final edition.

There is no node or object per person, rival or customer. Customers are numbers per segment.

### One week

`tick()` runs these steps in this order:

1. new month: reset the token meter (every fourth week);
2. engineering: each engineer's output (skill, morale, burnout, trait, crunch, ramp-up, team size,
   debt drag, AI agent boost) is split into features, bug fixes, debt paydown and operations; token
   use is metered;
3. market: customers won and lost per segment (product fit, price, reputation, marketing, rivals,
   bugs, incidents, support coverage);
4. servers and incidents: load, servers needed under the chosen plan, the chance of an outage;
5. money: revenue in, salaries, servers, agent seats, tokens, rent and marketing out;
6. people: morale, burnout, resignations (more when underpaid), time off;
7. reputation and the investor climate;
8. processes that take weeks: a fundraise and a sale of the company;
9. scheduled consequences of earlier event choices;
10. a chance of a random event card (none in the first five weeks);
11. new job candidates every four weeks;
12. expiry of temporary modifiers;
13. history recording;
14. the end check: $10M ARR, a sale, cash below zero, or week 260.

A week cannot pass while an event card is waiting for an answer (`can_tick()`).

### Public actions

The UI, the bots and the tests change the company only through methods such as `set_split`,
`set_crunch`, `launch`, `hire`, `fire`, `give_raise`, `give_time_off`, `post_job_ad`,
`set_price_step`, `set_marketing_step`, `start_campaign`, `set_server_plan`, `set_agent_tier`,
`set_agent_seats`, `set_token_budget_step`, `set_auto_topup`, `upgrade_office`, `start_raise`,
`shop_company` and `resolve_card`. Actions that can be refused return the reason as a short string
(empty when done). Several have a matching check (`can_launch`, `office_block_reason`,
`campaign_block_reason`, `raise_block_reason`, `shop_block_reason`), so the UI can disable a button
and show the reason in its tooltip before anyone presses it.

### Randomness and determinism

Every random draw in the simulation goes through the company's own `RandomNumberGenerator`, seeded
from the game seed, in a fixed order: names, candidates, rivals, events, outcomes. The bots have
their own generators. The UI uses neither. So a seed plus the same sequence of actions always gives
the same company. `state_hash()` is the SHA-256 of the full-precision, key-sorted JSON of the state;
`tests/test_determinism.gd` compares hashes across replays.

### Event cards

Cards are data in `data/events.json` (format tag `ronin-startup-wars-events`, version 1). Each card
has an id, a kind, a weight, a cooldown, requirements (for example a minimum team size, a launched
product or a person with a given trait as the subject), a headline and story with placeholders such
as `{name}` and `{rival}`, and two or three choices. A choice has effects applied now (`now`) and
optional `later` blocks: a delay range in weeks and weighted outcomes, each with effects and a
follow-up headline. `event_deck.gd` lists every known effect and requirement key and validates a
file against them; the tests validate the game's file and the example in `examples/`, and play every
choice of every card through the simulation.

Three cards are raised by the simulation itself rather than drawn at random: term sheets during a
fundraise, acquisition offers while the company is for sale, and outages.

### Rivals

Each rival has a style (copycat, incumbent or blitz) and runs a small weekly simulation: it ships
features, sets prices (copycats undercut yours), spends on marketing, raises money, burns cash and
can die. A dead rival's place is taken by a newcomer after 20 to 40 weeks. Rivals share the same
market pool as the player: their attractiveness per segment enters the same choice model as yours.

### Saves

`save_codec.gd` writes versioned JSON to `user://saves/` (three slots and an autosave). The envelope
holds a format tag, a version number, the game version, a timestamp, a summary for the load screen,
the state (`to_dict()`), and `exact`: every number of the state as base64 float64 in document order.
Godot's JSON reader can return a float one bit off, which is enough for a loaded company to drift;
on load, each number takes its exact value when the readable one agrees to nine digits, so hand
edits still win. Before a company is built, its shape is compared with a new company's (every field
present, the same kind of value, equal-length parallel arrays), and then its range is checked
(`SaveCodec.range_problem()`: every value that picks from a fixed table, such as the market, office,
price steps, traits, campaigns and event cards, is in range, the history series agree in length, and
the founder is on the staff); a damaged file is refused with the field named. Newer versions are
refused; older versions would be migrated step by step (version 1 is the only one so far).

## The game

### Controller and screens

`main.gd` is the only scene script. It owns the current screen (menu, setup, game, end), a stack of
overlays (event card, board deck, pause menu, settings, save slots, help), the weekly clock (1.2,
0.6 or 0.25 seconds a week, or one step at a time), autosave, settings, records and audio. Keys are
registered in the InputMap at start (`ACTIONS`, physical keys) and polled once a frame, so the same
code serves the keyboard, the tests and the tour. Esc always closes the top overlay or pauses.

Screens are built in code from small builders in `ui.gd` and a theme made in `skin.gd`: flat colour
blocks, square corners, two-pixel ink rules, the four-colour palette in `palette.gd` and two bundled
variable fonts cut into weights and widths in `fonts.gd`. The game screen has a top bar, the office,
key figures with sparklines, the work split and launch, and seven tabs whose contents come from
`panels.gd`. While the clock runs at the two fast speeds, the open tab is rebuilt at most once a
second (the rest of the screen updates every week); see `docs/PERFORMANCE.md`.

### The office and the pixel art

`office_view.gd` composes the whole office (room, desks, people, robots, props, popups) into one
`Image` per animation frame and draws it scaled with nearest filtering. `pixel_art.gd` draws every
sprite from code, including a 3 x 5 pixel font for signs. There are no image files to load.

### Sound

`synth.gd` builds every effect and the music loop into `AudioStreamWAV` buffers at start (the music
on a background thread, and only in windowed runs). `audio.gd` creates the Music and SFX buses, so
the project needs no bus layout file.

## Bots, balance and tools

`autoplayer.gd` has four policies (balanced, aggressive, frugal, random) that play through the public
actions. `tools/balance.gd` plays each over many seeds and writes `docs/BALANCE.md`;
`tests/test_autoplay.gd` checks that the outcome distribution stays neither trivial nor hopeless.
`tools/bench.gd` measures the weekly tick, the frame time of the live screen and each tab's rebuild.

## Tests

`tests/run_tests.gd` is a small runner: each suite is a `RefCounted` script with `test_*` methods
(which may be coroutines), and the exit code is 1 when anything fails. A Godot 4.5 `Logger` catches
every engine error and warning during a test and fails that test, and a watchdog stops a test that
hangs. The UI suite drives the real controller (button signals, the InputMap, and real mouse and key
events) with its settings, records and saves in the run's scratch folder, and measures that every
screen fits every interface size. `tools/lint.sh` loads every script with the analyzer's warnings
raised to errors.

Every file a test writes goes to `t.scratch`, a new folder for the run under the project's `.scratch/`
(`tests/scratch.gd`; ignored by git and by Godot), which the runner deletes at the end. The runner
also lists the game's user folder (`user://`, without Godot's own `logs/`) before and after the run
and fails the run if anything there changed, so a test can never touch a player's files.

## Screenshots

`src/game/tour.gd` runs only when the game is started with `-- --ronin-shots=<folder>`. It plays a
real game through the same handlers and key bindings a player uses, with the balanced bot making the
decisions, and saves frames through `addons/ronin_capture/`. A second copy of the company runs
headless with the same seed and bot, and the tour checks that both state hashes match every week. A
capture run keeps its settings, records and saves in `user://capture/` and ignores the real mouse.
