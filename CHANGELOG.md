# Changelog

All notable changes to this project are recorded here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses
[Semantic Versioning](https://semver.org/).

## [Unreleased]

Nothing yet.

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
