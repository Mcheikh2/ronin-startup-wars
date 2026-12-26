# Security

## Supported versions

Only the latest version (0.1.x, the newest commit of the main branch) receives fixes.

## What the game can touch

Ronin: Startup Wars is a single-player game that runs locally.

- **No network.** The game opens no connections: no HTTP requests, sockets, telemetry, analytics,
  accounts or update checks. It starts no other programs.
- **Files it writes**, all inside Godot's user data folder for the game (see the README's
  Configuration section): `settings.cfg`, `saves/*.json`, `records.json`, and `capture/` only while
  the screenshot tour runs. The tests and the benchmarks write only in a scratch folder of their own
  under `.scratch/` in the project, deleted at the end of each run; a test run that changes anything
  in the user data folder fails.
- **Files it reads**: its own project files, and the files above.

## Save files

Saves and records are plain JSON, read with Godot's JSON parser, which only produces numbers,
strings, booleans, arrays and dictionaries. The game never turns save data into Godot objects or
resources (no `str_to_var`, no `bytes_to_var` with objects, no `load()` of a user file), so a save
file cannot carry code. Before a company is built from a save, the loader checks the format tag, the
version, the shape of the data and the range of every value that picks from one of the game's tables
(market, office, prices, traits, campaigns, event cards and the like), and refuses a damaged file with
a reason. Saves are safe to share.

Values of the right shape and in range are trusted: editing a save can give a company any amount of
cash. That is a feature of a single-player game, not a vulnerability.

`settings.cfg` is a Godot `ConfigFile`, which the engine reads with its general Variant parser. The
game only uses its own keys from it and converts and clamps each value, but do not use a settings
file from someone you do not trust.

## Reporting a vulnerability

If you find a way for a file or an input to make the game do something it should not (run code,
write outside its user data folder, destroy saves), please report it privately:

- if the repository has private vulnerability reporting turned on, use it (on GitHub: the Security
  tab, "Report a vulnerability");
- otherwise, open an issue asking the maintainers for a private contact, without the details.

Include the Godot version, the operating system and the smallest file or steps that show the
problem. Please allow time for a fix before publishing the details.
