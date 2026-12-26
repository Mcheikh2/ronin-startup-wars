# Contributing

Thank you for helping. Bug reports, balance findings, new event cards, fixes and tests are all
welcome. Everyone taking part follows the [Code of Conduct](CODE_OF_CONDUCT.md).

## Reporting a bug or a balance problem

Open an issue with the bug template. The most useful thing you can add is the **seed**: the game is
deterministic, so the seed, the market, the founder trait and the week reproduce the company. A save
file (`saves/slot_1.json` and the others, see the README's Configuration section) is even better; it
is plain JSON and safe to attach. For balance, say which strategy feels too strong or too weak and,
if you can, show it with `tools/balance.gd` or `tools/trace.gd`.

## Setting up

1. Install Godot 4.5.1 (standard build).
2. From the project folder:

   ```sh
   godot --headless --path . --import
   godot --headless --path . -s res://tests/run_tests.gd
   GODOT=godot bash tools/lint.sh
   ```

   Both must end with exit code 0 before you open a pull request. The runner fails a test on any
   engine error or warning, not only on failed checks.

## Rules the code follows

These keep the game deterministic and testable. A pull request that breaks one will be asked to
change.

1. **The simulation stays plain.** Everything in `src/sim/` is a `RefCounted` class over plain
   fields and packed arrays: no nodes, no signals into the UI, no rendering, and no node or object
   per person, rival or customer.
2. **One source of randomness.** Every random draw in the simulation uses the company's `rng`, in a
   fixed order. Never call the global `randf()`, `randi()` or `randf_range()` in `src/sim/`, and never
   draw from the company's `rng` in the UI. A change that adds, removes or reorders draws changes
   every seed's story: say so in the pull request and regenerate `docs/BALANCE.md`.
3. **The UI only reads and calls actions.** Screens change the company only through its public
   actions (`hire`, `launch`, `set_split`, `resolve_card`, ...). The test
   `test_screens_do_not_change_the_company` checks this.
4. **Numbers live in `src/sim/tuning.gd`.** A balance change should be an edit there, followed by a
   new `docs/BALANCE.md`:

   ```sh
   godot --headless --path . -s res://tools/balance.gd -- --seeds=200 --out=docs/BALANCE.md
   ```

5. **Saves stay loadable.** If you add a field to the saved state (`to_dict()` and `from_dict()`),
   raise `SAVE_VERSION` in `tuning.gd` and add a step to `SaveCodec.migrate()` that fills the field
   in for older saves. Loading checks a save's shape against a new company and refuses one that
   lacks a field, so without the migration old saves stop loading.
6. **Typed GDScript, no `class_name`.** Refer to other scripts with `const X := preload("...")` and
   use static types. `tools/lint.sh` raises the analyzer's warnings to errors and must pass.
7. **Every screen fits.** The interface must fit the 1600 x 900 canvas at 80, 90 and 100%; the test
   `test_every_screen_fits_every_interface_size` measures it. The tab column never scrolls sideways.

## Tests

Add a test with every rule you add or change, in the suite it belongs to (`tests/test_sim_rules.gd`
for the economy, `tests/test_events.gd` for cards, `tests/test_ui_smoke.gd` for screens). A test is a
method named `test_*` that calls `t.check(condition, "what should be true")` or
`t.eq(actual, expected, "...")`; UI tests may `await`. Run one suite with
`-- --only=<part of its file name>`.

A test that writes a file puts it under `t.scratch`, the run's own scratch folder (a new folder in
`.scratch/`, deleted when the run ends; `tests/scratch.gd`), never in `user://`: the runner lists the
game's user folder before and after the run and fails a run that changed it. The UI harness already
points the game's settings, records, saves and capture folder there.

## Event cards

Cards are data in `data/events.json`. [examples/README.md](examples/README.md) explains the format
with a complete card and how to try it. The tests validate every card and play every choice; run
them after adding one. Keep the tone: a dry newspaper headline about ordinary work, every choice
costs something, no real people, companies or products, nothing cruel about groups of people.

## Art, sound and text

The look is a Swiss poster: flat blocks of bone, ink, signal orange and deep green, square corners,
two-pixel rules, Archivo and Space Grotesk. No gradients, glows, glass effects, rounded cards or
emoji. Pixel art and sound are made by code (`src/ui/pixel_art.gd`, `src/audio/synth.gd`); new art
or sound should be too, or be your own original work. Fonts must be under the SIL Open Font License.
List every new asset in `assets/ATTRIBUTION.md`, and anything third-party in
`THIRD_PARTY_NOTICES.md`.

If a change alters what the screens look like, regenerate the screenshots with the tour (the command
is in `docs/screenshots/README.md`) instead of editing images, and look at every one.

## Pull requests

- One topic per pull request, with a short description of what changed and why.
- Fill in the checklist of the pull request template.
- Add a line to `CHANGELOG.md` under "Unreleased".
- Commit messages: a short summary line in the imperative ("Add the office dog card"), then why.

## Licence of contributions

By contributing you agree that your code is released under the MIT licence ([LICENSE](LICENSE)) and
your art, sound and writing under CC BY 4.0 ([ASSETS_LICENSE.md](ASSETS_LICENSE.md)), the same terms
as the rest of the project.

## Inside the RONIN Labs workspace

On the RONIN Labs build machine, Godot runs through the workspace's isolation helper,
`tools/godot-iso.sh` in `ronin-apps`, instead of plain `godot`:

```sh
source "<ronin-apps>/tools/env.sh"     # sets $GODOT_ISO, $GODOT and $RONIN_ROOT
bash "$GODOT_ISO" --headless --path . --import
bash "$GODOT_ISO" --headless --path . -s res://tests/run_tests.gd
```

The helper takes the same arguments as `godot`. It keeps Godot's editor settings, editor caches and
`user://` data in `.godot-home/` inside the project (ignored by git), so runs never touch the
machine's own Godot settings and projects do not share caches. Everyone else uses the plain `godot`
commands above.

`tests/import_trials.sh` measures the first-import crash described in `VERIFICATION.md` ("Wave 2
fixes"). For each run it clones this repository afresh, gives Godot an empty home of its own (or a
copy of a used one, with `--seed-home=DIR`), imports, and reports crashes and incomplete imports:

```sh
GODOT=godot bash tests/import_trials.sh 6 my-check            # as committed
GODOT=godot bash tests/import_trials.sh 6 threaded --threads=on
```

Its clones go to `.wave2/import-trials/` (ignored by git and by Godot).
