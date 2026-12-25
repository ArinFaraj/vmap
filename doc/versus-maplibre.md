# vmap beside MapLibre

<!-- Written by tool/versus.sh. Change that, not this page. -->

## In a browser: MapLibre GL JS

The same views, style (OpenFreeMap Liberty) and tiles in vmap and in
MapLibre GL JS 6.23.1, in the same browser. Each cell is vmap / MapLibre
and the better one is bold. Less is better in every row but the suite.

|  | zurich-flat | paris-flat | paris-tilted | new-york | erbil | zermatt | globe |
| --- | --- | --- | --- | --- | --- | --- | --- |
| First full picture, ms | 1,150 / **837** | 1,736 / **1,371** | 1,455 / **1,448** | 2,168 / **1,546** | 1,768 / **1,090** | 1,359 / **914** | 994 / **607** |
| The same, with vmap_start.js in vmap's page, ms | 970 / **837** | 1,625 / **1,371** | **1,276** / 1,448 | 1,908 / **1,546** | 1,763 / **1,090** | 1,308 / **914** | 867 / **607** |
| Moving frame, the map's own code, ms | **2.2** / 3.8 | **2.4** / 3.4 | **2.5** / 5.8 | **3.5** / 6.8 | **2.7** / 4.4 | 2.6 / **2.4** | 2.0 / **1.1** |
| Moving frame, all work on the page's thread, ms | 4.9 / **4.4** | 5.5 / **3.9** | **5.4** / 6.5 | **6.7** / 7.3 | 5.9 / **5.1** | 5.6 / **3.0** | 4.8 / **1.8** |
| Moving frame, processor time of all the page's threads, ms | 7.7 / **6.2** | 8.8 / **5.4** | 8.7 / **8.2** | 10.7 / **9.2** | 9.5 / **6.6** | 9.3 / **4.8** | 7.7 / **2.8** |
| Draw calls a moving frame | **143** / 471 | **181** / 500 | **174** / 620 | **429** / 1,050 | **140** / 423 | **45** / 64 | **22** / 49 |
| Uniform calls a moving frame | **197** / 787 | **191** / 696 | **250** / 955 | **557** / 1,781 | **198** / 713 | **72** / 171 | **37** / 95 |
| Thousand indices a moving frame | 510 / **413** | **6,505** / 6,541 | 1,082 / **1,013** | 6,094 / **1,970** | 1,875 / **1,703** | **1,660** / 3,168 | **766** / 838 |
| KB sent to the GPU a moving frame | **31** / 143 | **27** / 104 | **43** / 288 | **148** / 170 | **31** / 282 | 27 / **16** | 5 / **2** |
| GPU buffers, MB | 4 / 4 | 71 / **59** | **10** / 12 | 63 / **16** | **16** / 17 | 21 / **7** | 5 / **2** |
| GPU textures and frame buffers, MB | 173 / **35** | 88 / **34** | 173 / **37** | 121 / **37** | 88 / **37** | 326 / **132** | 187 / **33** |
| Memory of the page and its workers, MB | 147 / **66** | 175 / **89** | 156 / **81** | 162 / **83** | 158 / **83** | 155 / **71** | 149 / **55** |
| Frames drawn in two seconds at rest | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |

### Where vmap loses in at least one view

- First full picture, ms: worse in 7 and better in 0 of 7 views, 1.00 to 1.64 times MapLibre's.
- The same, with vmap_start.js in vmap's page, ms: worse in 6 and better in 1 of 7 views, 0.88 to 1.62 times MapLibre's.
- Moving frame, the map's own code, ms: worse in 2 and better in 5 of 7 views, 0.43 to 1.82 times MapLibre's.
- Moving frame, all work on the page's thread, ms: worse in 5 and better in 2 of 7 views, 0.83 to 2.67 times MapLibre's.
- Moving frame, processor time of all the page's threads, ms: worse in 7 and better in 0 of 7 views, 1.06 to 2.75 times MapLibre's.
- Thousand indices a moving frame: worse in 4 and better in 3 of 7 views, 0.52 to 3.09 times MapLibre's.
- KB sent to the GPU a moving frame: worse in 2 and better in 5 of 7 views, 0.11 to 2.50 times MapLibre's.
- GPU buffers, MB: worse in 4 and better in 2 of 7 views, 0.83 to 3.94 times MapLibre's.
- GPU textures and frame buffers, MB: worse in 7 and better in 0 of 7 views, 2.38 to 5.67 times MapLibre's.
- Memory of the page and its workers, MB: worse in 7 and better in 0 of 7 views, 1.90 to 2.71 times MapLibre's.

### Where vmap wins in every view that differs

- Draw calls a moving frame: worse in 0 and better in 7 of 7 views, 0.28 to 0.70 times MapLibre's.
- Uniform calls a moving frame: worse in 0 and better in 7 of 7 views, 0.25 to 0.42 times MapLibre's.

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

### With the steps of round 2 joined, at b01056d

Processor time of the whole app while moving, ms a second, the mean and the
single runs:

|  | vmap | maplibre |
| --- | --- | --- |
| Tilted Erbil | **344** (394, 316, 323) | 401 (404, 399, 400) |
| Tilted New York (a tie) | 384 (401, 380, 371) | 382 (390, 399, 356) |
| Flat zoom | **399** (401, 402, 395) | 472 (470, 477, 470) |

The rest:

|  | vmap | maplibre |
| --- | --- | --- |
| Memory footprint of the app, MB | **463** (475, 501, 414) | 546 (546, 547, 545) |
| UI thread, p99 build of a frame, tilted Erbil, ms | 3.1 to 3.9 | **0.5 to 0.6** |
| The same, tilted New York, ms | 3.2 to 3.3 | **0.5 to 0.6** |
| The same, flat zoom, ms | 3.1 to 3.6 | **0.5 to 0.6** |
| Frames drawn at rest | none | none |

- vmap is ahead on tilted Erbil, in the flat zoom and in memory, level on tilted
  New York, and behind on the UI thread, where `maplibre` does little, as it
  works on threads of its own.

The first full picture of a flat Paris in browsers on the same machine, beside
MapLibre GL JS, median, ms:

|  | vmap | vmap with vmap_start.js | MapLibre GL JS |
| --- | --- | --- | --- |
| Chrome | 384 | **334** | 420 |
| Firefox | 629 | **470** | 666 |
| WebKit | 584 | 536 | **319** |

vmap is sooner in Chrome and Firefox, with and without the script, and later in
WebKit.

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
