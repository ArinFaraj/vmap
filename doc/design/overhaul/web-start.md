# Web start: where the time goes, and what was done about it

Step 2B of round 2. [M] was measured, [R] read in the source, [J] judged.

## Result

First full picture, flat Paris at zoom 14, 1280 by 800, median of 10 loads of
each, taken in turns, with the labels and look steps joined [M]:

| Build | Full picture | Against MapLibre |
| --- | --- | --- |
| Before | 3,050 ms | 2.28 times |
| Now, with nothing asked of the app | 1,917 ms | 1.44 times |
| Now, with the start script in the page | 1,708 ms | 1.28 times |
| MapLibre GL JS 6.23.1 | 1,336 ms | 1.00 |

- The target of 1.3 times is met here with the script, and not without it. 1.0
  is not reached.
- This machine has four cores, a software GPU and a server with no delay. Draw
  calls are left out, for both maps. The ratio on a real GPU has to be measured
  there: the experiment read 1.52 to 1.70 here and 1.9 to 2.1 on one.
- Handing pictures to the page waits for the software GPU. With that left out
  too, an earlier build of the same day read 1.25 with the script and 1.41
  without, against 1.36 and 1.42 with it [M].
- The last picture is the same in three views (flat Paris, tilted Paris, tilted
  New York): no channel of a pixel differs by more than 2 of 255 [M].

## Tilted views, hills, and the script again

After the three steps were joined, three views were looked at again. Full picture
in ms, median of 5 loads each, in turns [M]:

| Draw calls left out | Erbil | Zermatt | New York |
| --- | --- | --- | --- |
| Joined steps | 2,016 | 2,423 | 2,109 |
| The same, with the script | 2,023 | 2,490 | 2,297 |
| Now | 1,945 | 1,578 | 2,381 |
| Now, with the script | 1,839 | 1,596 | 2,348 |

| Drawn on the software GPU | Erbil | Zermatt | New York |
| --- | --- | --- | --- |
| Joined steps | 3,495 | 13,533 | 7,464 |
| The same, with the script | 4,005 | 14,503 | 6,597 |
| Now | 3,475 | 5,103 | 7,031 |
| Now, with the script | 4,052 | 5,508 | 6,714 |
| MapLibre GL JS 6.23.1 | 1,686 | 5,750 | 2,354 |

- **New York told idle too early.** Buildings past the ground tiles were still
  loading and were not counted, so it drew up to 34 more frames after idle. They
  count now: 0 to 2 frames follow. The time before was that of an unfinished
  picture, so the later one is not a loss. With drawing it swings between 4.0
  and 7.8 seconds from load to load, before and now, and no gain is claimed.
- **The script built tiles twice.** Tiles cut from one tile of data went to
  different workers than the map asks. In Erbil 5 of 14 were built twice. Over
  hills it planned the view without what the map adds for raised ground. Both are
  fixed.
- **Hills rose slowly.** The map eased up to their height over about 50 frames and
  asked for other tiles on the way. Until the first whole picture it now stands
  there at once, on every platform. Drawn natively, Zermatt settles in 4.9
  seconds against 22.8, the Matterhorn in 6.4 against 28.6 [M].
- **The script still loses here when frames are drawn:** about 600 ms in Erbil and
  400 in Zermatt. Its two workers, Flutter's start and a software GPU share four
  cores, and Flutter's first frame comes 150 to 400 ms later [M]. That this is
  the reason is judged: without the drawing the loss is gone. A real GPU has to
  show whether the script pays there in these views.
- Six of nine native pictures are the same to the pixel. Zermatt, its shaded views
  and the Matterhorn differ in 0.02 to 0.32% of the pixels: the map stands at the
  exact height, not within half a metre of it, and a few names are chosen
  otherwise [M]. The new pictures repeat exactly.

## A correction

The report of the experiment said that MapLibre fades its labels in for 300 ms
at the start, too. It does not: `fadeDuration` is 0 until the map has been idle
once (`map.ts`, line 4554) [R], and its first placement is whole. vmap now does
the same: up to the first whole picture nothing fades, and labels are placed at
once. From then on fades are as before.

## What was done

| Piece | Where |
| --- | --- |
| Workers start with the engine, the style does not wait for vmap's fonts, a missing glyph range builds only the labels again, `-O3` | the experiment |
| `vmap_start.js`, a script a page may use to have the first view's tiles built while Flutter loads | `assets/`, README |
| Nothing fades before the first whole picture, and a frame may prepare tiles for 12 ms until then | `frame_painter.dart`, `labels/` |
| Labels wait for vmap's fonts rather than being drawn by Flutter and thrown away | `labels/`, `style_resources.dart` |
| Roofs triangulated without a copy, no remainders in the inner loops: about 55 ms | `extrusion.dart` |
| A tile's properties decoded when the style asks for them, not every name in every language. With the row above from 1.42 to 1.34 with the script, 1.54 to 1.42 without | `mvt.dart` |

`onIdle` was told too early. It now also waits for sprites, glyphs and the names
of tiles that were sent ahead of them, so it comes later than before by what
those take. Four faults came to light with it, each of which could leave a load
without its labels, and are fixed: `onIdle` did not wait for sprites and glyphs;
a tile sent ahead of its names counted as done; a frame drawn before its page
element existed was not drawn again; and any font Flutter loaded threw every
label away. Of 64 loads since, 64 ended with their labels [M].

## The start script

It needs the style, the first view and the map's size. The style is an address
or a style document; the built in styles gain nothing yet, as their palette
cannot be read in a worker. A map that opens on another place, zoom or style
ends in the same picture and only loses the head start [M]. The tests are in
`test/ahead_test.dart`.

The map waits for the script's style 50 ms at most and for its TileJSON not at
all, so an address that does not answer costs the map nothing. The address of
the tiles, told again by the map, used to call off the tiles the script's
workers had under way, which on a slow network lost the head start and more.
Tests hold both.

## WebKit

On a Mac with a real GPU, flat Paris took 584 ms in WebKit, 536 with the script,
against 319 for MapLibre; in Chrome 384 and 334 against 420. Profiled here in
WebKitGTK 2.52 [M]:

- **Flutter's JavaScript build.** Flutter leaves WebAssembly off in WebKit by
  default (`browser_environment.js`) [R], so it gets dart2js and CanvasKit. The
  same build in Chrome tells idle 270 ms later than the WebAssembly one. Turning
  WebAssembly on with `wasmAllowList` is no way out here: even a page with one
  red box stays white.
- **Downloads of a worker wait for the page's thread.** In WebKit an answer to a
  worker's `fetch` came only between the page's tasks, and Flutter's start has
  tasks of up to 350 ms. The script's workers had the style after 490 ms and the
  tiles after 905.
- **Building tiles is not slower.** The worker's script, run in WebKit's engine
  alone, builds five tiles in 0.73 s, against 0.74 in Chrome's. It compiles on
  other cores though: held to one core it takes 2.7 s against 1.2, so four cores
  shared with a software GPU make WebKit look worse here than on a Mac [J].

The script now asks for the style and the TileJSON itself, before Flutter
starts, and tells the workers. Full picture in WebKit, flat Paris, medians of
loads in turns [M]:

| | Draw calls left out, 7 loads | Drawn, 5 loads | Tilted, drawn, 5 loads |
| --- | --- | --- | --- |
| Without the script | 3,062 | 4,627 | 2,720 |
| Script before | 3,025 | 4,931 | 2,660 |
| Script now | 2,733 | 4,383 | 2,636 |
| MapLibre GL JS 6.23.1 | 1,754 | 2,638 | 2,196 |

Single loads spread by about 10%. Chrome did not change: 1,991 ms before and
1,983 now with the script, 1,992 without it, in 9 loads each. In that round the
script gained nothing in Chrome here; in one of 7 loads before it gained 180 ms,
and on the Mac 50.

What only a real Safari can show:

- how much of this is left with a real GPU and more cores;
- where the page's thread is held there. `index.html?...&frames=log` prints each
  frame, and Safari's timeline shows the tasks before the first;
- whether a page with WebAssembly allowed draws in Safari itself, and how fast.

## Tried, with no gain beyond the noise [M]

One or three workers instead of two, no fade on bare ground alone, a glyph
worker started early, a bigger frame budget alone, workers compiled to wasm, and
glyph ranges asked for as soon as the style is there.

## What is left

- Tiles are the longest part: with the script the last one is built at about
  1,190 of 1,540 ms in a load looked at closely, and each takes 90 to 210 ms
  in a worker that has just started [M].
- After it come 4 to 5 frames in which labels are placed and drawn, about
  350 ms, half of it waiting for the software GPU [M].
- Flutter's own start is about 310 ms (an empty page) [M].

## Checks

- MapLibre suite with `--gpu`: 1,418 of 1,778 in scope with the labels step,
  1,417 with the look step too, floor 1,410 [M].
- After the changes to tilted views and hills: suite 1,418, GPU tests 37 pass.
  `symbol-z-order/pitched` passed in the full run before them and not in the one
  after; run alone it fails three times of three on both builds [M].
  `terrain/below-sea-level-high-zoom` passes now and did not before.
- GPU tests: 34 pass. Package tests: all pass but "clearing the cache goes past a
  folder it cannot delete", which cannot pass as the root user [M].
- New York (40.7075, -74.0095, zoom 15.7, pitch 68, bearing 20) with the built in
  styles settles and then asks for no frame in 15 s [M].
- Native, this step alone against the start of the round: GPU memory of tiles
  9% less in flat Paris, the same in tilted Paris and New York. A moving frame
  takes 5.2 and 4.5 ms against 5.1 and 5.0. Tilted Paris is settled after 20.3,
  21.5 and 19.7 s against 23.1, 22.5 and 23.4, on the software GPU [M].
- Not checked here: Firefox, Safari itself, a real GPU, a real network.

## Measuring again

- `tool/web_load.sh` for the medians.
- `bench/lib/empty_web.dart` is the empty Flutter page.
- `index.html?...&early=0` switches the start script off, `&frames=log` writes
  what each frame drew and still waited for to the console.

## The steps in the experiment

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

Loading and drawing overlap: tiles join the picture while others are built.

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
   (300 ms) after the last tile. MapLibre fades nothing at the start.

Processor time of a whole load, all threads: about 8.7 s before, 6.1 s in the
experiment [M], 2.4 s for MapLibre and 0.3 s for the empty Flutter page (both
from an earlier run). 2.4 s of the 6.1 are the browser compiling and collecting
garbage on its own threads. With four cores that takes time from the map.

## Every 100 ms, in the experiment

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
