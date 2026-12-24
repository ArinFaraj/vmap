# Web start: where the time goes, and what the experiment gains

Step 2B of round 2. [M] was measured, [R] read in the source, [J] judged.

## Result

First full picture, flat Paris at zoom 14, 1280 by 800, median of 10 loads of
each, taken in turns [M]:

| Build | Full picture | Against MapLibre |
| --- | --- | --- |
| Before | 3,120 ms | 2.15 times |
| Experiment, with nothing asked of the app | 2,473 ms | 1.70 times |
| Experiment, with a start script in the page | 2,212 ms | 1.52 times |
| MapLibre GL JS 6.23.1 | 1,454 ms | 1.00 |

- The goal of 1.0 times is not met. 29% of the time is gone, about 760 ms are
  still missing.
- Flutter's own start is about 310 ms (an empty page, to the end of its first
  frame) [M]. That is a fifth of MapLibre's whole time, so Flutter alone does
  not rule the goal out.
- The last picture is the same in three views (flat Paris, tilted Paris, tilted
  New York): no pixel differs by more than 1 in 255, which is also how far two
  loads of the old build differ [M].

`tool/web_load.sh` gave 2.25 and 2.21 times before, 1.58 and 1.67 after, five
loads each [M]. The machine has four cores, a software GPU and a server with
no delay. Draw calls are left out, as always in that tool.

## The steps

One traced load of each. Tracing makes a load 10 to 15% slower, so these do not
add up to the medians above. Times are in ms from opening the page [M].

| Step | Before | Experiment | MapLibre |
| --- | --- | --- | --- |
| Page, scripts, Flutter's download and start | 0 to 300 | 0 to 400 | 0 to 160 |
| Style asked for | 410 | 18 | 163 |
| First tile asked for | 916 | 180 | 306 |
| Tiles read and built, in workers | 916 to 3,080 | 180 to 1,720 | 340 to 1,560 |
| From the last tile built to the full picture | 480 | 810 | 110 |
| Full picture | 3,560 | 2,529 | 1,667 |

Loading and drawing overlap: tiles join the picture while others are built,
and MapLibre's 300 ms label fade starts before its worker is done.

What held the start up before:

1. **Nothing ran at once (0 to 916).** The page loaded, then Flutter, then the
   app, then the style, then vmap's fonts one after another, then the workers.
   The style waited for fonts that a style with its own glyphs does not need.
2. **The page's thread stood still (600 to 930).** It waited in
   `transferToImageBitmap` for the GPU process, which was making the context and
   compiling shaders. The workers were created at about 600 but only got their
   first message after that.
3. **Two workers were busy for 2.1 seconds each (900 to 3,080).** MapLibre's one
   worker needs 1.2 seconds for the same nine tiles. Many tiles were built
   twice, whole, because a glyph range was missing the first time.
4. **Frames drawn meanwhile.** About 77 frames were painted while tiles were
   still on their way, and `transferToImageBitmap` took 960 ms of the page's
   thread. On a software GPU this is too large.
5. **The end.** Tile fades (200 ms), buildings rising (350 ms) and label fades
   (300 ms) after the last tile. MapLibre has a 300 ms label fade too.

Processor time of a whole load, all threads: about 8.7 s before, 6.1 s in the
experiment [M], 2.4 s for MapLibre and 0.3 s for the empty Flutter page (both
from an earlier run). 2.4 s of the 6.1 are the browser compiling and collecting
garbage on its own threads. With four cores that takes time from the map.

## What the experiment does

Medians from separate runs of 4 to 8 loads, so single steps are good to about
100 ms [M].

| Piece | Gain | Needs the app? |
| --- | --- | --- |
| Workers start with the engine; the style does not wait for vmap's fonts; a missing glyph range rebuilds only the labels; the worker script is compiled with `-O3` | about 330 ms | no |
| Workers fetch the style and build the first view's tiles while Flutter loads, then hand them to the map | 260 ms by the 10 loads above, more in earlier runs | yes, a script in `index.html` |
| The tile builder split into small functions, which the browser compiles sooner, and faster packing of points | about 150 to 300 ms | no |

`-O3` drops implicit type checks and keeps range checks. `-O4` was about 5%
faster in the workers but drops range checks, so it is not used.

The start script has to know the first view (centre, zoom, size) and the style.
A wrong place, a wrong zoom and a style address that does not exist were tried:
the map still ended with the same picture [M], only the head start is lost.
That case needs a test in the full build.

Tried and dropped, no gain beyond the noise [M]: one or three workers instead
of two, tiles shown without a fade on empty ground, starting the glyph worker
early, letting a frame prepare several tiles, and workers compiled to wasm
(encoding their answers took far longer).

## What is left

About 760 ms to MapLibre. In the traces, some 700 ms of it lie after the last
tile is built: 810 ms against 110. In that time the page's thread is busy
without a pause, with frames of 20 to 50 ms, tiles joining one a frame, two
rounds of label placement and the fades.

| Idea | Where | Expected [J] |
| --- | --- | --- |
| Split the paint function of the engine, which the browser spends about 315 ms compiling on a thread of its own, and the label placement (204 ms) | frame loop (2A), labels (2C) | 100 to 170 ms. Leaving that compiling out altogether gave up to 170 ms [M] |
| Place labels once, when the first view's tiles are there, not after some of them | labels (2C) | about 100 ms |
| Fewer frames before the first tiles are there | frame loop (2A) | not known, needs a real GPU |
| Building walls: whole numbers without division in the inner loop | `extrusion.dart` (2A) | 35 ms of worker time |
| Glyph ranges handed over by the workers and not fetched again; the shader bundle asked for by the page | 2B | 50 to 100 ms |

Together this makes about 1.2 to 1.3 times on this machine [J]. Whether 1.0 can
be reached depends on the GPU part, which a software driver shows too large.

## Checks

- MapLibre suite with `--gpu`: 1,418 of 1,778 in scope, floor 1,410 [M].
- GPU tests: 34 pass. Tests of the adapter and the example pass [M].
- Package tests: 496 pass, one fails: "clearing the cache goes past a folder it
  cannot delete". It takes away write permission, which does not bind the root
  user these tests ran as. The experiment does not touch that code [R].
- Not checked: Firefox and Safari, a real GPU, a real network, native start
  time and memory. The builder changes also run on phones; tests and the suite cover their output,
  not their speed.

## Every 100 ms

Busy ms in each 100 ms, one traced load each [M]. "Tiles" is two workers
together, so up to 200. "Raster" is Flutter's own drawing worker, "GPU" the
main thread of the browser's GPU process.

| | Before | | | | Experiment | | | | MapLibre | | |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| From | Page | Raster | Tiles | GPU | Page | Raster | Tiles | GPU | Page | Worker | GPU |
| 0 | 43 | 0 | 0 | 3 | 44 | 0 | 107 | 7 | 43 | 13 | 0 |
| 100 | 99 | 0 | 0 | 1 | 99 | 0 | 177 | 0 | 61 | 25 | 12 |
| 200 | 62 | 0 | 0 | 0 | 93 | 0 | 200 | 1 | 91 | 42 | 1 |
| 300 | 99 | 0 | 0 | 4 | 50 | 0 | 200 | 0 | 58 | 99 | 13 |
| 400 | 97 | 0 | 0 | 1 | 99 | 0 | 200 | 0 | 0 | 100 | 0 |
| 500 | 97 | 27 | 0 | 1 | 100 | 0 | 200 | 6 | 19 | 100 | 0 |
| 600 | 100 | 100 | 0 | 39 | 100 | 0 | 200 | 1 | 9 | 100 | 0 |
| 700 | 99 | 100 | 0 | 72 | 97 | 0 | 200 | 0 | 5 | 100 | 0 |
| 800 | 99 | 90 | 179 | 30 | 97 | 12 | 200 | 3 | 3 | 100 | 0 |
| 900 | 54 | 95 | 195 | 15 | 100 | 0 | 200 | 52 | 3 | 100 | 0 |
| 1000 | 8 | 100 | 200 | 68 | 97 | 65 | 200 | 2 | 2 | 100 | 0 |
| 1100 | 6 | 35 | 200 | 28 | 100 | 100 | 200 | 97 | 0 | 100 | 0 |
| 1200 | 4 | 0 | 200 | 0 | 100 | 100 | 200 | 42 | 7 | 100 | 0 |
| 1300 | 1 | 0 | 200 | 0 | 99 | 100 | 200 | 30 | 48 | 100 | 7 |
| 1400 | 88 | 23 | 200 | 32 | 100 | 60 | 193 | 28 | 99 | 100 | 19 |
| 1500 | 99 | 49 | 200 | 58 | 99 | 20 | 102 | 13 | 100 | 62 | 31 |
| 1600 | 100 | 33 | 200 | 46 | 95 | 100 | 100 | 40 | 67 | 0 | 13 |
| 1700 | 100 | 64 | 200 | 73 | 100 | 59 | 15 | 64 |  |  |  |
| 1800 | 100 | 38 | 200 | 39 | 100 | 51 | 0 | 59 |  |  |  |
| 1900 | 99 | 48 | 200 | 60 | 98 | 52 | 0 | 54 |  |  |  |
| 2000 | 98 | 44 | 200 | 45 | 100 | 52 | 0 | 56 |  |  |  |
| 2100 | 100 | 62 | 200 | 77 | 100 | 65 | 0 | 63 |  |  |  |
| 2200 | 100 | 55 | 200 | 50 | 100 | 64 | 0 | 59 |  |  |  |
| 2300 | 100 | 64 | 200 | 60 | 100 | 68 | 0 | 62 |  |  |  |
| 2400 | 100 | 56 | 193 | 67 | 100 | 65 | 0 | 58 |  |  |  |
| 2500 | 100 | 53 | 200 | 57 | 29 | 14 | 0 | 14 |  |  |  |
| 2600 | 100 | 55 | 200 | 59 |  |  |  |  |  |  |  |
| 2700 | 97 | 58 | 113 | 59 |  |  |  |  |  |  |  |
| 2800 | 100 | 55 | 100 | 55 |  |  |  |  |  |  |  |
| 2900 | 99 | 61 | 100 | 68 |  |  |  |  |  |  |  |
| 3000 | 99 | 60 | 80 | 57 |  |  |  |  |  |  |  |
| 3100 | 100 | 61 | 0 | 55 |  |  |  |  |  |  |  |
| 3200 | 100 | 64 | 0 | 57 |  |  |  |  |  |  |  |
| 3300 | 100 | 65 | 0 | 59 |  |  |  |  |  |  |  |
| 3400 | 100 | 63 | 0 | 54 |  |  |  |  |  |  |  |
| 3500 | 60 | 40 | 0 | 36 |  |  |  |  |  |  |  |

## Measuring again

- `tool/web_load.sh` for the medians.
- `bench/lib/empty_web.dart` is the empty Flutter page.
- `index.html?...&early=0` switches the start script off, `&frames=log` writes
  what each frame drew and still waited for to the console.
