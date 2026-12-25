# Third-party notices

Ronin: Startup Wars uses very little that it did not make itself: the Godot engine to run, two
fonts, and, only in the continuous-integration workflow, one GitHub Action. Each is listed below with
its licence as read from the item itself (the engine's own licence text, the fonts' embedded name
tables and bundled licence files, the action's LICENSE file). Everything else in this repository is
original; see [assets/ATTRIBUTION.md](assets/ATTRIBUTION.md).

| Item | Version | Used for | Shipped in this repository | Licence |
|---|---|---|---|---|
| Godot Engine | 4.5.1 stable (official) | Runs the game, the tests and the tools | No | MIT |
| Archivo | 2.001 (variable, width and weight axes) | Poster headlines and big numbers | Yes, `assets/fonts/Archivo-Variable.ttf` | SIL Open Font License 1.1 |
| Space Grotesk | 2.000 (variable, weight axis) | Body text, labels and figures | Yes, `assets/fonts/SpaceGrotesk-Variable.ttf` | SIL Open Font License 1.1 |
| RoninCapture | as in `addons/ronin_capture/` | In-engine screenshots for the documentation | Yes | RONIN Labs' own code, MIT under [LICENSE](LICENSE) |
| actions/checkout | v4 | The CI workflow only (never run so far) | No | MIT |

## Godot Engine

The game runs on Godot 4.5.1. This repository does not contain or redistribute the engine; you
install it yourself. Its licence, as returned by `Engine.get_license_text()` in Godot 4.5.1:

```
Copyright (c) 2014-present Godot Engine contributors (see AUTHORS.md).
Copyright (c) 2007-2014 Juan Linietsky, Ariel Manzur.

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

The engine itself contains third-party components with their own licences
(`Engine.get_copyright_info()` lists 95 of them in 4.5.1). They come with your Godot download. If you
export this game and distribute the result, you distribute the engine too: include Godot's licence
and its third-party notices as described in Godot's guide
[Complying with licenses](https://docs.godotengine.org/en/stable/about/complying_with_licenses.html).

## Archivo

- File: `assets/fonts/Archivo-Variable.ttf`, downloaded from the Google Fonts repository
  (`https://raw.githubusercontent.com/google/fonts/main/ofl/archivo/Archivo%5Bwdth,wght%5D.ttf`) and
  renamed. SHA-256 `0e094a7d3c7c4c25cf1310c4b30014f1dae9332220b1c2c88f4fa996f0b05053`.
- Embedded name table: "Copyright 2020 The Archivo Project Authors
  (https://github.com/Omnibus-Type/Archivo)"; designer Hector Gatti; vendor
  http://www.omnibus-type.com; version 2.001; licence "This Font Software is licensed under the SIL
  Open Font License, Version 1.1."
- Full licence: [assets/fonts/Archivo-OFL.txt](assets/fonts/Archivo-OFL.txt) (the `OFL.txt` from the
  same folder of the Google Fonts repository). It names no Reserved Font Name.

## Space Grotesk

- File: `assets/fonts/SpaceGrotesk-Variable.ttf`, downloaded from the Google Fonts repository
  (`https://raw.githubusercontent.com/google/fonts/main/ofl/spacegrotesk/SpaceGrotesk%5Bwght%5D.ttf`)
  and renamed. SHA-256 `acad6de1fc93436f5c0f1f4137751ef04f1aea3063e7036535970ffcfbd79f72`.
- Embedded name table: "Copyright 2020 The Space Grotesk Project Authors
  (https://github.com/floriankarsten/space-grotesk)"; designer Florian Karsten; vendor
  https://fonts.floriankarsten.com; version 2.000; licence "This Font Software is licensed under the
  SIL Open Font License, Version 1.1."
- Full licence: [assets/fonts/SpaceGrotesk-OFL.txt](assets/fonts/SpaceGrotesk-OFL.txt). It names no
  Reserved Font Name.

The fonts are used unmodified. The game picks weights and widths of the variable fonts at run time
(`src/ui/fonts.gd`); no derived font files are made or shipped.

## RoninCapture

`addons/ronin_capture/ronin_capture.gd` is the RONIN Labs studio's screenshot helper, copied into
this project from the studio's shared tools. It was written by RONIN Labs, carries no licence of its
own and is distributed here under this repository's MIT licence. It does nothing unless the game is
started with `--ronin-shots=<folder>`.

## actions/checkout

Used only by `.github/workflows/ci.yml`, which has not been run. Not part of the game. Licence file of
the action's repository (https://github.com/actions/checkout): "The MIT License (MIT)", "Copyright
(c) 2018 GitHub, Inc. and contributors". The workflow also downloads the official Godot 4.5.1 Linux
build from Godot's GitHub releases (MIT, above).
