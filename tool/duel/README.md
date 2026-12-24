# vmap beside the maplibre package

`duel.dart` moves one camera through tilted Erbil, tilted New York and a flat
zoom, drawn by vmap or, with `--dart-define=RIVAL=true`, by `maplibre` 0.5.0,
both with the Liberty style. For each move, and for five still seconds after
it, it prints the processor time of the whole app a second, skipped frames,
build times and memory.

Copy `bench/` elsewhere, point its `vmap` paths at the checkout, run
`flutter pub add maplibre:0.5.0`, put `duel.dart` in its `lib/` and build it
with `-t lib/duel.dart` in profile mode. macOS needs a deployment target of
14.3 for `maplibre`. `VMAP_BACKGROUND=1` keeps the window off the screen and
`OUT=<path prefix>` saves a picture before each move.

Take runs in turns, at least three of each: single runs differ by a third.
