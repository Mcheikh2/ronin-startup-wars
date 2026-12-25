# Roadmap

What comes next, roughly in order. Nothing here is promised by a date.

## Next

- **No hitch at the fastest speeds.** Update the team and news tabs' rows in place instead of
  rebuilding them once a second (today one frame of roughly 90 to 240 ms with a big team; see
  `docs/PERFORMANCE.md`).
- **Exported builds** for Windows, Linux and macOS once Godot's export templates are installed,
  and a first test of the game on Linux and macOS.
- **Run the CI workflow** for real once the repository is hosted, and fix whatever it finds.
- **Listen to the sound.** The effects and the music are synthesised and have only been checked for
  errors; tune their levels and character by ear.
- **Balance the developer tools market.** The balanced bot wins 33 of 66 games there, against 56 and
  57 of 67 in the other two markets (`docs/BALANCE.md`).

## Later

- **Larger interface sizes and other screen shapes.** A layout that grows beyond 100% and adapts to
  16:10 and ultrawide screens.
- **More event cards**, and loading extra cards from a file in the user folder, validated the same
  way as the built-in ones.
- **Accessibility:** check the palette for colour-blind players, offer bigger text, and make every
  control reachable by keyboard focus as well as by shortcut.
- **Translations:** move the interface text and the cards out of the code into translatable files.
- **Scenario seeds:** a short list of curated starts (a hostile market, a rich rival, a tiny
  runway) with their measured difficulty.

## Not planned

- Online features, accounts or telemetry.
- Micromanagement such as placing desks or walls: the game is about decisions.
