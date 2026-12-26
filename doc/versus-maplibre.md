# vmap beside MapLibre

<!-- Written by tool/versus.sh. Change that, not this page. -->

## In a browser: MapLibre GL JS

The same views, style (OpenFreeMap Liberty) and tiles in vmap and in
MapLibre GL JS 6.23.1, in the same browser. Each cell is vmap / MapLibre
and the better one is bold. Less is better in every row but the suite.

|  | zurich-flat | paris-flat | paris-tilted | new-york | erbil | zermatt | globe |
| --- | --- | --- | --- | --- | --- | --- | --- |
| First full picture, ms | 929 / **640** | 1,351 / **1,015** | 1,087 / **1,053** | 1,557 / **1,040** | 1,300 / **788** | 1,047 / **725** | 798 / **449** |
| The same, with vmap_start.js in vmap's page, ms | 840 / **640** | 1,177 / **1,015** | **1,011** / 1,053 | 1,364 / **1,040** | 1,259 / **788** | 1,026 / **725** | 712 / **449** |
| Moving frame, the map's own code, ms | **1.9** / 3.2 | **2.0** / 2.5 | **2.0** / 3.9 | **2.3** / 4.2 | **2.0** / 2.9 | 2.1 / **1.7** | 1.7 / **0.9** |
| Moving frame, all work on the page's thread, ms | 4.4 / **3.7** | 4.4 / **2.9** | 4.3 / 4.3 | **4.5** / 4.6 | 4.4 / **3.4** | 4.5 / **2.3** | 4.1 / **1.4** |
| Moving frame, processor time of all the page's threads, ms | 7.2 / **5.1** | 6.8 / **4.3** | 7.0 / **5.7** | 7.2 / **6.2** | 7.0 / **4.8** | 7.2 / **3.8** | 6.5 / **2.3** |
| Draw calls a moving frame | **143** / 471 | **198** / 509 | **179** / 621 | **456** / 1,067 | **142** / 423 | **46** / 64 | **22** / 49 |
| Uniform calls a moving frame | **198** / 787 | **210** / 708 | **258** / 956 | **594** / 1,810 | **201** / 713 | **75** / 171 | **38** / 95 |
| Thousand indices a moving frame | 510 / **413** | 7,128 / **6,648** | 1,115 / **1,015** | 6,487 / **2,001** | 1,906 / **1,703** | **1,715** / 3,168 | **778** / 838 |
| KB sent to the GPU a moving frame | **32** / 144 | **28** / 109 | **43** / 288 | **71** / 175 | **32** / 281 | 28 / **16** | 5 / **2** |
| GPU buffers, MB | 4 / 4 | 62 / **59** | **10** / 12 | 63 / **16** | **16** / 17 | 21 / **8** | 5 / **2** |
| GPU textures and frame buffers, MB | 74 / **35** | 72 / **34** | 75 / **37** | 105 / **37** | 72 / **37** | 161 / **132** | 93 / **33** |
| Memory of the page and its workers, MB | 148 / **64** | 172 / **90** | 156 / **82** | 168 / **83** | 158 / **82** | 155 / **70** | 149 / **55** |
| Frames drawn in two seconds at rest | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |

### Where vmap loses in at least one view

- First full picture, ms: worse in 7 and better in 0 of 7 views, 1.03 to 1.78 times MapLibre's.
- The same, with vmap_start.js in vmap's page, ms: worse in 6 and better in 1 of 7 views, 0.96 to 1.60 times MapLibre's.
- Moving frame, the map's own code, ms: worse in 2 and better in 5 of 7 views, 0.51 to 1.89 times MapLibre's.
- Moving frame, all work on the page's thread, ms: worse in 5 and better in 1 of 7 views, 0.98 to 2.93 times MapLibre's.
- Moving frame, processor time of all the page's threads, ms: worse in 7 and better in 0 of 7 views, 1.16 to 2.83 times MapLibre's.
- Thousand indices a moving frame: worse in 5 and better in 2 of 7 views, 0.54 to 3.24 times MapLibre's.
- KB sent to the GPU a moving frame: worse in 2 and better in 5 of 7 views, 0.11 to 2.50 times MapLibre's.
- GPU buffers, MB: worse in 4 and better in 2 of 7 views, 0.83 to 3.94 times MapLibre's.
- GPU textures and frame buffers, MB: worse in 7 and better in 0 of 7 views, 1.22 to 2.84 times MapLibre's.
- Memory of the page and its workers, MB: worse in 7 and better in 0 of 7 views, 1.90 to 2.71 times MapLibre's.

### Where vmap wins in every view that differs

- Draw calls a moving frame: worse in 0 and better in 7 of 7 views, 0.29 to 0.72 times MapLibre's.
- Uniform calls a moving frame: worse in 0 and better in 7 of 7 views, 0.25 to 0.44 times MapLibre's.

### Where the two are even

- Frames drawn in two seconds at rest: worse in 0 and better in 0 of 7 views, no ratio.

### MapLibre's render tests

|  | vmap | MapLibre |
| --- | --- | --- |
| All tests | 1,425 of 1,873 | its own tests |
| Tests of what vmap sets out to draw | 1,419 of 1,778 | its own tests |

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
