# Licence of the original assets

Copyright (c) 2026 RONIN Labs.

The original art, sound, writing and screenshots of Ronin: Startup Wars are licensed under the
**Creative Commons Attribution 4.0 International** licence (CC BY 4.0).

- Summary: https://creativecommons.org/licenses/by/4.0/
- Legal code: https://creativecommons.org/licenses/by/4.0/legalcode

You may share and adapt them for any purpose, including commercially, as long as you give
appropriate credit, link to the licence and say whether you changed anything. A suitable credit:

> "Ronin: Startup Wars" by RONIN Labs, licensed under CC BY 4.0.

## What this covers

| Asset | Where |
|---|---|
| The event cards: headlines, stories, choices and outcomes | `data/events.json` |
| The example event card | `examples/event-card.json` |
| The game icon | `icon.svg` |
| The screenshots | `docs/screenshots/*.png` |
| The pixel art (people, desks, robots, props, rooms, the 3 x 5 pixel lettering), the icons, the sound effects and the music loop | Made at run time by the code in `src/ui/` and `src/audio/` |
| The written text inside the code: names of people, companies, rivals, investors and buyers, tutorial memos, help text, headlines | `src/sim/names.gd`, `src/sim/tuning.gd`, `src/sim/company_sim.gd`, `src/ui/` |
| The documentation | `README.md`, `docs/` and the other Markdown files |

The pixel art and the sound exist only as code that draws and synthesises them. That code is
software and is licensed under the MIT licence in [LICENSE](LICENSE), like every other `.gd` file;
the pictures and sounds it produces may also be used under CC BY 4.0 as described here.

## What this does not cover

- The two fonts in `assets/fonts/` (Archivo and Space Grotesk) are not RONIN Labs' work. They are
  under the SIL Open Font License 1.1; see [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
- The Godot engine, which is not part of this repository (MIT, see the same file).

All companies, people, investors and products in the game are invented. Any resemblance to real
ones is a coincidence.

Every asset is listed one by one in [assets/ATTRIBUTION.md](assets/ATTRIBUTION.md).
