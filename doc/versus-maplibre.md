# vmap beside MapLibre

<!-- Written by tool/versus.sh. Change that, not this page. -->

## In a browser: MapLibre GL JS

The same views, style (OpenFreeMap Liberty) and tiles in vmap and in
MapLibre GL JS 6.23.1, in the same browser. Each cell is vmap / MapLibre
and the better one is bold. Less is better in every row but the suite.

|  | zurich-flat | paris-flat | paris-tilted | new-york | erbil | zermatt | globe |
| --- | --- | --- | --- | --- | --- | --- | --- |
| First full picture, ms | 988 / **795** | 1,600 / **1,269** | **1,224** / 1,313 | 1,669 / **1,355** | 1,639 / **949** | 1,152 / **865** | 1,125 / **565** |
| The same, with vmap_start.js in vmap's page, ms | 892 / **795** | 1,335 / **1,269** | **1,129** / 1,313 | 1,478 / **1,355** | 1,559 / **949** | 1,211 / **865** | 1,045 / **565** |
| Moving frame, the map's own code, ms | **0.9** / 3.0 | **0.8** / 2.5 | **1.0** / 4.0 | **1.7** / 4.7 | **0.9** / 3.1 | **1.1** / 1.9 | **0.6** / 0.8 |
| Moving frame, all work on the page's thread, ms | **1.4** / 3.4 | **1.3** / 2.9 | **1.5** / 4.4 | **2.3** / 5.0 | **1.3** / 3.5 | **1.6** / 2.3 | **1.0** / 1.3 |
| Moving frame, processor time of all the page's threads, ms | **2.5** / 4.9 | **2.7** / 4.4 | **2.8** / 6.1 | **4.0** / 6.7 | **2.5** / 4.9 | **2.8** / 4.1 | 2.2 / **2.1** |
| Draw calls a moving frame | **72** / 471 | **109** / 508 | **114** / 620 | **262** / 1,067 | **66** / 423 | **35** / 64 | **17** / 49 |
| Uniform calls a moving frame | **100** / 787 | **97** / 708 | **142** / 955 | **290** / 1,810 | **92** / 713 | **52** / 171 | **33** / 95 |
| Thousand indices a moving frame | 512 / **413** | **6,506** / 6,648 | 1,117 / **1,013** | 6,510 / **2,001** | 1,908 / **1,703** | **1,714** / 3,168 | **778** / 838 |
| KB sent to the GPU a moving frame | **31** / 143 | **69** / 106 | **43** / 288 | **125** / 172 | **28** / 281 | 25 / **16** | 5 / **2** |
| GPU buffers, MB | 4 / 4 | 75 / **59** | **10** / 12 | 64 / **16** | **16** / 17 | 21 / **7** | 5 / **2** |
| GPU textures and frame buffers, MB | 69 / **35** | 69 / **34** | 69 / **37** | 102 / **37** | 69 / **37** | 143 / **132** | 69 / **33** |
| Memory of the page and its workers, MB | 112 / **66** | 138 / **90** | 119 / **80** | 134 / **85** | 124 / **82** | 119 / **69** | 116 / **55** |
| Frames drawn in two seconds at rest | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |

### Where vmap loses in at least one view

- First full picture, ms: worse in 6 and better in 1 of 7 views, 0.93 to 1.99 times MapLibre's.
- The same, with vmap_start.js in vmap's page, ms: worse in 6 and better in 1 of 7 views, 0.86 to 1.85 times MapLibre's.
- Moving frame, processor time of all the page's threads, ms: worse in 1 and better in 6 of 7 views, 0.46 to 1.05 times MapLibre's.
- Thousand indices a moving frame: worse in 4 and better in 3 of 7 views, 0.54 to 3.25 times MapLibre's.
- KB sent to the GPU a moving frame: worse in 2 and better in 5 of 7 views, 0.10 to 2.50 times MapLibre's.
- GPU buffers, MB: worse in 4 and better in 2 of 7 views, 0.83 to 4.00 times MapLibre's.
- GPU textures and frame buffers, MB: worse in 7 and better in 0 of 7 views, 1.08 to 2.76 times MapLibre's.
- Memory of the page and its workers, MB: worse in 7 and better in 0 of 7 views, 1.49 to 2.11 times MapLibre's.

### Where vmap wins in every view that differs

- Moving frame, the map's own code, ms: worse in 0 and better in 7 of 7 views, 0.25 to 0.75 times MapLibre's.
- Moving frame, all work on the page's thread, ms: worse in 0 and better in 7 of 7 views, 0.34 to 0.77 times MapLibre's.
- Draw calls a moving frame: worse in 0 and better in 7 of 7 views, 0.15 to 0.55 times MapLibre's.
- Uniform calls a moving frame: worse in 0 and better in 7 of 7 views, 0.13 to 0.35 times MapLibre's.

### Where the two are even

- Frames drawn in two seconds at rest: worse in 0 and better in 0 of 7 views, no ratio.

### MapLibre's render tests

|  | vmap | MapLibre |
| --- | --- | --- |
| All tests | 1,445 of 1,873 | its own tests |
| Tests of what vmap sets out to draw | 1,439 of 1,778 | its own tests |

The expected pictures are drawn by MapLibre, so a test can show vmap
equal or behind, never ahead.

### How it was measured

Chrome/159.0.8154.112, 4 cores, WebGL by
`ANGLE (Google, Vulkan 1.3.0 (SwiftShader Device (Subzero) (0x0000C0DE)), SwiftShader driver)`.

- 1280 by 800. Counts and memory at pixel ratio 2, times at 1.
- Times are the median of 5 runs, each in a fresh browser context, the
  two maps in turns. Tiles come from a cache on the same machine.
- This machine has no GPU. Draws, clears and blits were left out wherever
  something was timed or counted, so the times are the maps' own work and
  say nothing about frame rates.
- A full picture is the time from opening the page to the map saying it is idle.
  vmap's page is a Flutter app and starts Flutter first. `vmap_start.js` is a
  script an app may add to its page; MapLibre has the same times in both rows.
- The moving camera goes along a short path in 60 steps, one a browser frame,
  after the tiles of the whole path were loaded.
- vmap's own code is its paint, MapLibre's is its render call. The page's
  thread also holds Flutter's frame, and all threads Flutter's drawing worker
  and the tile workers of both.
- GPU memory is counted from the sizes given to WebGL, with each canvas's own
  buffer. Copies the browser keeps are not in it. Neither map multisamples here.
- vmap draws buildings farther away than MapLibre, which adds draws and indices.

`tool/versus.sh` measures again and writes this page.

## In a Flutter app: the package maplibre 0.5.0

Measured by hand, not by `tool/versus.sh`: macOS with a real GPU, 120 Hz,
profile mode, the Liberty style, a window of 2550 by 2196 pixels. These
numbers do not compare with those above. They are means of 3 runs taken in
turns, and single runs of one build differ by up to a third.

### With the steps of round 2 joined, at e0249a1

Processor time of the whole app while moving, ms a second:

|  | vmap | maplibre |
| --- | --- | --- |
| Tilted Erbil | **332** | 404 |
| Tilted New York | **340** | 389 |
| Flat zoom | **406** | 449 |

The rest:

|  | vmap | maplibre |
| --- | --- | --- |
| Memory footprint of the app, MB (single runs) | **456** (480, 478, 411) | 542 (537, 541, 547) |
| UI thread, p99 build of a frame, tilted Erbil, ms | 2.5 to 2.9 | **0.5** |
| The same, tilted New York, ms | 2.5 to 2.6 | **0.5** |
| The same, flat zoom, ms | 2.7 | **0.5** |
| Processor time at rest, ms a second | 1 to 2 | not recorded |

- vmap takes less processor time on all three moves and less memory, and is behind
  on the UI thread, where `maplibre` does little, as it works on threads of its own.

The first full picture of a flat Paris in browsers on the same machine, beside
MapLibre GL JS, ms:

|  | vmap before round 2 | vmap | vmap with vmap_start.js | MapLibre GL JS |
| --- | --- | --- | --- | --- |
| Chrome | 1033 | 400 | **349** | 420 |
| Firefox | 1307 | 648 | **483** | 677 |
| WebKit | 1149 | 601 | 481 | **326** |

vmap is sooner in Chrome and Firefox, with and without the script, and slower in
WebKit, where Flutter runs its JavaScript build.

### Before the steps of round 2 were joined

Processor time of the whole app while moving, ms a second:

|  | vmap before round 2 | vmap with the labels experiment | maplibre |
| --- | --- | --- | --- |
| Tilted Erbil | 361 | **293** | 327 |
| Tilted New York (a tie) | 338 | 291 | 297 |
| Flat zoom | 289 | **245** | 334 |

No gap between vmap and `maplibre` here is clearly larger than the spread of
single runs, so more runs are needed to call one sure. New York is a tie.

The rest:

|  | vmap before round 2 | vmap with the labels experiment | maplibre |
| --- | --- | --- | --- |
| UI thread, p99 build of a frame, ms | 3.2 to 4.0 | 2.4 to 3.8 | **0.3 to 0.5** |
| Memory footprint of the app, MB | 574 | 604 | **544** |
| Graphics memory in that, MB | not recorded | 255 | **213** |
| Frames drawn at rest | none | none | none |
| Kurdish text | **joined** | **joined** | letters left unjoined |

- vmap loses on the UI thread, as `maplibre` works on threads of its own, and
  on memory. With the labels experiment the Dart heap holds about 155 MB.
- Footprints of single runs of vmap were 511 to 608 MB, so the 30 MB between its
  two builds are not certain.
- Less is better in every row with a number.

### With an early join of labels, web start and look

Another session, so its numbers do not compare with the ones above. The build
is a trial join (labels at 9ae71c9, web start at efba060, look at aca504d), not
the joined branch.

Processor time of the whole app while moving, ms a second:

|  | vmap with labels, web start and look | maplibre |
| --- | --- | --- |
| Tilted Erbil | 352 | **342** |
| Tilted New York | 277 | **268** |
| Flat zoom | 347 | **302** |

One run of each side skipped frames and looks disturbed, so this is a tie to
slightly behind, not a win.

The rest:

|  | vmap with labels, web start and look | maplibre |
| --- | --- | --- |
| UI thread, p99 build of a frame, ms | 2.1 to 4.0 | **0.2 to 0.5** |
| Memory footprint of the app (single runs), MB | 571 (511, 609, 593) | **545** (547, 539, 548) |
| Frames drawn at rest | none | none |

- The UI thread times are of the undisturbed runs.

The app that measured this is `tool/duel` on the branch `overhaul/duel`. Its
numbers are kept in `tool/versus/flutter_package.json`.
