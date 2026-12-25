# Examples

## An extra event card: `event-card.json`

An original card in the same format as the game's own cards in `data/events.json`. It is not loaded
by the game; it shows how a card is put together and is checked by the tests like the real ones.

> **THE DAILY STANDUP HAS NOT ENDED SINCE TUESDAY**
> 1. Timebox it to fifteen minutes, with a kitchen timer
> 2. Move it to a chat thread (consequences 2 to 5 weeks later, one of two outcomes)
> 3. Let it run. It is basically a podcast now (consequences 3 to 6 weeks later)

It can appear once the team has four people or more (`"requires": {"min_team": 4}`).

### Try it in the game

1. Copy the card (the object inside `"events"`) into the `"events"` array of `data/events.json`.
2. Run the event tests:

   ```sh
   godot --headless --path . -s res://tests/run_tests.gd -- --only=test_events
   ```

   They validate the whole file (every key must be one the game knows, chances must add up to 1,
   delays must make sense) and play every choice of every card through the simulation, including
   the delayed consequences. The example's own test notices that the card is now in the game and
   checks that it was copied unchanged. This was tried with this card: the suite passes both
   before and after copying it.
3. Play. Random cards can come from week 5 on, so with four people or more the standup will
   eventually overrun.

### The format, briefly

| Field | Meaning |
|---|---|
| `id` | Unique name of the card. |
| `kind` | One of `chaos`, `people`, `market`, `money`, `product`, `macro`, `rival`, `absurd`, `system` (the last is for cards the simulation raises itself). |
| `weight` | How likely it is to be drawn compared with the other eligible cards. |
| `cooldown` | Weeks before it can come back. |
| `requires` | Conditions, all of which must hold: for example `min_team`, `launched`, `min_customers`, or a `subject` (`cowboy`, `junior`, `burned_out`, ...), the person the story is about. The full list is `KNOWN_REQUIRES` in `src/sim/event_deck.gd`. |
| `headline`, `deck` | The front-page headline (capitals) and the story. Placeholders such as `{name}`, `{rival}`, `{company}` and `{product}` are filled in. |
| `choices` | Two or three. Each has a `label`, a short `hint`, effects applied `now`, and `later` blocks: a `delay` of `[min, max]` weeks and weighted `outcomes`, each with `p` (the chances add up to 1), `effects` and a follow-up `headline`. |

Most effects take a number (`"cash": -5000`, `"morale_all": 2`). Temporary modifiers (`velocity`,
`churn`, `valuation`, `server_cost`, `revenue_mod`) take `[amount, weeks]`, and `customers_add`
takes `[segment, amount]`. The full list is `KNOWN_EFFECTS` in `src/sim/event_deck.gd`, and what
each one does is in `_apply()` in `src/sim/company_sim.gd`.

Keep the tone of the existing cards: a dry newspaper headline about ordinary work, choices that all
cost something, and no real people, companies or products.

## A known run: the screenshot tour's company

Seed 2276, "Pocket Lint Labs", developer tools, a cowboy founder, played by the balanced bot. It
reaches $10M ARR in week 252. Print it quarter by quarter, headless:

```sh
godot --headless --path . -s res://tools/trace.gd -- --seed=2276 --market=0 --trait=cowboy --name="Pocket Lint Labs"
```

The last lines of that output on the build machine:

```
OUTCOME: ARR target reached at week 252  ARR $10.02M  exit $0  stake $0
incidents 9  launches 24  rounds 4  departures 5  cards 62
```

Because the simulation is deterministic, the same command prints the same game on any machine
running Godot 4.5.1. It is also the game in `docs/screenshots/`, which the tour plays on screen:

```sh
godot --path . --resolution 1600x900 -- --ronin-shots="<absolute path to an empty folder>"
```

## Other tools

```sh
# the outcome distribution of four bot strategies over 200 seeds (about 40 s here)
godot --headless --path . -s res://tools/balance.gd -- --seeds=200 --out=docs/BALANCE.md

# the weekly tick, headless; then the live screen in a window; then each tab's rebuild
godot --headless --path . -s res://tools/bench.gd -- --sim --games=30
godot --path . --resolution 1600x900 -s res://tools/bench.gd -- --frames --seconds=12
godot --headless --path . -s res://tools/bench.gd -- --tabs

# seeds that make a good tour (long game, a win, a featured card after week 18)
godot --headless --path . -s res://tools/tour_seed.gd -- --from=2200 --to=2300
```
