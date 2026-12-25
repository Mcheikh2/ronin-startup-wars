# Performance

Measured on 2026-12-25 with `tools/bench.gd`. Every number below was printed by that script; none is
estimated. Re-run the commands to get your own.

**Machine:** AMD Ryzen 9 7900X, NVIDIA GeForce RTX 5070 Ti, Windows 11 Pro (build 26300), Godot
4.5.1 stable, Compatibility renderer (OpenGL). The machine was shared with other builds running at
the same time, so the numbers move between runs; all runs are listed rather than the best one.

## Simulation: one weekly tick

```sh
godot --headless --path . -s res://tools/bench.gd -- --sim --games=30
```

Thirty full games (seeds 5000 to 5029, the three markets and eight founder traits in turn) played
by the balanced bot, 6,663 simulated weeks per run. `Time.get_ticks_usec()` is read around the bot's
decisions and, separately, around `CompanySim.tick()`, so the tick column is the simulation alone.

| Run | Tick mean | p50 | p95 | p99 | max | Bot decisions mean |
|---|---|---|---|---|---|---|
| 1 | 289.6 µs | 238 µs | 652 µs | 900 µs | 1,635 µs | 118.8 µs |
| 2 | 379.5 µs | 263 µs | 838 µs | 2,135 µs | 45,585 µs | 158.9 µs |
| 3 | 266.4 µs | 223 µs | 597 µs | 859 µs | 1,506 µs | 107.1 µs |
| 4 | 311.6 µs | 262 µs | 690 µs | 999 µs | 1,946 µs | 128.8 µs |
| 5 | 298.6 µs | 252 µs | 663 µs | 971 µs | 3,235 µs | 123.3 µs |

Run 2 ran straight after a windowed run; its 45.6 ms maximum is a single stall that no other run
shows. A tick costs about a quarter of a millisecond, so at the fastest speed (four weeks a second)
the simulation needs a little over 1 ms per second of play.

The balance harness gives an independent figure: 200 seeds times four policies, 119,427 simulated
weeks in 41.1 s, which is 343.9 µs per week including the bots (`docs/BALANCE.md`).

## Rendering: frame time of the live game screen

```sh
godot --path . --resolution 1600x900 -s res://tools/bench.gd -- --frames --seconds=12
```

The tour's company (seed 2276) is played headless to week 170, then shown in a real 1600 x 900 window
with the team tab open (the most expensive tab) and the clock at the fastest speed: every frame
animates the office, and four times a second a week passes and the screen updates (in the runs whose
logs were kept, 45 to 47 weeks passed and the office had 27 people at the end). Event cards are
answered with the number keys so the clock keeps running. Vsync is off and the frame rate is
uncapped, so the numbers are the cost of a frame rather than the monitor's refresh. The time between
consecutive `process_frame` signals is recorded for 12 seconds.

| Run | Frames | Mean | p50 | p95 | p99 | Max | Frames over 33 ms |
|---|---|---|---|---|---|---|---|
| before the tab throttle | 5,577 | 2.15 ms | 1.21 ms | 2.83 ms | 57.84 ms | 100.19 ms | not counted |
| after, 1 | 6,986 | 1.72 ms | 1.16 ms | 3.06 ms | 5.98 ms | 113.50 ms | not counted |
| after, 2 | 7,521 | 1.60 ms | 1.11 ms | 2.18 ms | 6.92 ms | 241.23 ms | 21 |
| after, 3 | 8,041 | 1.49 ms | 1.08 ms | 2.49 ms | 5.13 ms | 94.78 ms | 19 |
| after, 4 | 7,893 | 1.52 ms | 1.13 ms | 2.39 ms | 3.73 ms | 117.30 ms | 18 |
| after, 5 (final code) | 9,510 | 1.26 ms | 1.00 ms | 1.87 ms | 3.13 ms | 86.36 ms | 18 |

A normal frame takes about 1 ms. The slow frames are the weekly rebuild of the open tab.

## What one tab rebuild costs

```sh
godot --headless --path . -s res://tools/bench.gd -- --tabs
```

The same company at week 170 (28 people, 141 headlines). Each tab is rebuilt five times; "build" is
the call that creates its controls, "next frame" is the frame that lays them out.

| Tab | Build (median) | Next frame (median) |
|---|---|---|
| 1 Company | 4.8 ms | 2.1 ms |
| 2 Product | 4.1 ms | 2.9 ms |
| 3 Team | 35.2 ms | 13.9 ms |
| 4 Market | 7.7 ms | 2.2 ms |
| 5 Money | 3.1 ms | 3.8 ms |
| 6 Ops | 4.5 ms | 2.3 ms |
| 7 News | 23.1 ms | 9.0 ms |

Before the change, the weekly refresh rebuilt the open tab every week, so at four weeks a second the
team tab cost about 50 ms four times a second. Now, while the clock runs at the two fast speeds, the
weekly refresh rebuilds the open tab at most once a second (`TAB_REBUILD_MSEC` in
`src/ui/game_screen.gd`); the top bar, the figures and the office still update every week. Pausing,
stepping one week, normal speed and every click rebuild at once. A test covers this
(`test_fast_clock_rebuilds_the_tab_at_most_once_a_second`).

**Known limitation:** with a big team and the team tab open at a fast speed there is still one long
frame about once a second (up to roughly 90 to 240 ms in the runs above, including the layout frame).
The fix is to update the rows in place instead of rebuilding them; it is on the roadmap.
