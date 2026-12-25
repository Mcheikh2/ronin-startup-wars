# Changelog

All notable changes to this project are recorded here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses
[Semantic Versioning](https://semver.org/).

## [Unreleased]

### Fixed (wave 2, 2026-12-25)

- The first import of a fresh clone no longer crashes in Godot 4.5.1's threaded importer: the project
  imports on one thread (`editor/import/use_multiple_threads=false`). In fresh-clone trials 5 of 12
  threaded imports crashed on a machine where Godot had run before, 0 of 24 on one thread.
- `.godot-home/` (the workspace's isolation helper) is ignored by git; `tests/import_trials.sh`
  repeats the first import on fresh clones and counts crashes.

Fixes from the independent review of 2026-12-25 (`VERIFICATION.md`). The save format is unchanged.

### Fixed

- A save holding values the game cannot use (a market, office, price step, trait, campaign or event
  card that does not exist, history series of different lengths, a split with no work in it, a staff
  list without the founder) is now refused with the field named. Before, it loaded and the first week
  raised script errors.
- HIRE on a tab waiting for its once-a-second rebuild at the fast speeds hires the person on the card
  or nobody; before, it could hire whoever had taken that card's place in a new candidate list. RAISE
  and REST find their person the same way.
- A company that reaches week 260 is dated Y5 W52 and VOL. 5 on its final edition and road, not
  Y6 W01 and VOL. 6, and the chart no longer labels a sixth year.
- CONTINUE on an autosave that cannot be loaded opens the load screen with the reason instead of
  doing nothing; an unreadable autosave is labelled as such on the menu.
- `tools/lint.sh` skips folders with a `.gdignore`, so scratch scripts no longer fail it.
- README: `records.json` keeps totals and the last 30 results; the menu shows the totals.

### Changed

- README: the first `godot --headless --path . --import` of a fresh clone can crash inside Godot
  4.5.1 (7 of 20 on the build machine); the install step says to run it again. The CI workflow
  retries the import once.

### Added

- Four tests for the fixes above (73 in all), and the reviewer's probes and capture scripts in
  `tools/review/`.

## [0.1.0] - 2026-12-25

The first version. It runs from source with Godot 4.5.1; no exported builds exist.

### Added

- A weekly simulation of a software company over five years: three markets and three customer
  segments, people with roles, skills, salaries, morale, burnout and eight traits, a work split
  between features, bugs, debt and operations, technical debt and bugs, servers and incidents, AI
  agent seats with monthly token budgets, pricing, marketing and campaigns, five offices, funding
  from pre-seed to Series C, selling the company, and three simulated rivals on the same market.
- Two ways to win ($10M ARR, or a sale that makes the founder's stake worth $30M) and one way to
  lose (cash below zero); a run ends after 260 weeks either way.
- 40 event cards as newspaper front pages, with consequences that arrive weeks later.
- Screens: main menu, new company setup with a preview of the seed's founder and rivals, the game
  screen with seven tabs and a pixel-art office drawn from code, the board deck, the final edition,
  pause menu, settings, save slots, controls sheet and six tutorial memos.
- Settings saved to `user://settings.cfg`; three save slots and an autosave as versioned JSON with an
  exact copy of every number; a record of the last 30 finished companies.
- Synthesised sound effects and music.
- Headless test runner and six suites (rules, events, determinism, saves, bot play, screens), a strict
  analyzer pass, a balance harness with a published report, benchmarks and a screenshot tour that
  checks itself against a headless copy of the same game.
