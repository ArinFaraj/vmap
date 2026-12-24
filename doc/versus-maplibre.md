# vmap beside MapLibre

<!-- Written by tool/versus.sh. Change that, not this page. -->

## In a browser: MapLibre GL JS

The same views, style (OpenFreeMap Liberty) and tiles in vmap and in
MapLibre GL JS 6.23.1, in the same browser. Each cell is vmap / MapLibre
and the better one is bold. Less is better in every row but the suite.

|  | zurich-flat | paris-flat | paris-tilted | new-york | erbil | zermatt | globe |
| --- | --- | --- | --- | --- | --- | --- | --- |
| First full picture, ms | 1,781 / **1,264** | 2,670 / **1,952** | 2,216 / **2,138** | 2,964 / **2,228** | 2,592 / **1,560** | 2,465 / **1,347** | 1,382 / **816** |
| The same, with vmap_start.js in vmap's page, ms | 1,744 / **1,264** | 2,499 / **1,952** | 2,452 / **2,138** | 2,943 / **2,228** | 2,727 / **1,560** | 2,746 / **1,347** | 1,295 / **816** |
| Moving frame, the map's own code, ms | **4.1** / 6.6 | **4.0** / 5.6 | **4.2** / 9.0 | **6.5** / 9.8 | **4.0** / 6.1 | 4.2 / **3.6** | 3.1 / **1.7** |
| Moving frame, all work on the page's thread, ms | 8.0 / **7.4** | 8.1 / **6.4** | **8.0** / 9.9 | 10.7 / **10.5** | 7.9 / **7.0** | 8.5 / **4.6** | 7.0 / **2.7** |
| Moving frame, processor time of all the page's threads, ms | 12.7 / **10.0** | 12.8 / **9.0** | 12.5 / 12.5 | 19.0 / **13.3** | 12.2 / **9.8** | 13.0 / **7.4** | 11.7 / **4.4** |
| Draw calls a moving frame | **138** / 464 | **175** / 508 | **174** / 610 | **428** / 1,050 | **138** / 423 | **44** / 63 | **21** / 49 |
| Uniform calls a moving frame | **239** / 775 | **220** / 707 | **335** / 940 | **699** / 1,782 | **252** / 712 | **71** / 170 | **44** / 95 |
| Thousand indices a moving frame | 493 / **406** | **6,293** / 6,648 | 1,082 / **997** | 6,061 / **1,969** | 1,845 / **1,702** | **1,632** / 3,141 | **753** / 838 |
| KB sent to the GPU a moving frame | **60** / 140 | **49** / 106 | **90** / 289 | **158** / 167 | **62** / 282 | 45 / **16** | 8 / **2** |
| GPU buffers, MB | 4 / 4 | 71 / **59** | **10** / 12 | 65 / **16** | 17 / 17 | 22 / **7** | 5 / **2** |
| GPU textures and frame buffers, MB | 189 / **35** | 203 / **34** | 255 / **37** | 203 / **37** | 203 / **37** | 326 / **132** | 171 / **33** |
| Memory of the page and its workers, MB | 151 / **65** | 162 / **89** | 160 / **82** | 151 / **84** | 145 / **80** | 159 / **70** | 136 / **56** |
| Frames drawn in two seconds at rest | 0 / 0 | 0 / 0 | 0 / 0 | 15 / **0** | 0 / 0 | 0 / 0 | 0 / 0 |

### Where vmap loses in at least one view

- First full picture, ms: worse in 7 and better in 0 of 7 views, 1.04 to 1.83 times MapLibre's.
- The same, with vmap_start.js in vmap's page, ms: worse in 7 and better in 0 of 7 views, 1.15 to 2.04 times MapLibre's.
- Moving frame, the map's own code, ms: worse in 2 and better in 5 of 7 views, 0.47 to 1.82 times MapLibre's.
- Moving frame, all work on the page's thread, ms: worse in 6 and better in 1 of 7 views, 0.81 to 2.59 times MapLibre's.
- Moving frame, processor time of all the page's threads, ms: worse in 6 and better in 0 of 7 views, 1.00 to 2.66 times MapLibre's.
- Thousand indices a moving frame: worse in 4 and better in 3 of 7 views, 0.52 to 3.08 times MapLibre's.
- KB sent to the GPU a moving frame: worse in 2 and better in 5 of 7 views, 0.22 to 4.00 times MapLibre's.
- GPU buffers, MB: worse in 4 and better in 1 of 7 views, 0.83 to 4.06 times MapLibre's.
- GPU textures and frame buffers, MB: worse in 7 and better in 0 of 7 views, 2.47 to 6.89 times MapLibre's.
- Memory of the page and its workers, MB: worse in 7 and better in 0 of 7 views, 1.80 to 2.43 times MapLibre's.
- Frames drawn in two seconds at rest: worse in 1 and better in 0 of 7 views, no ratio.

### Where vmap wins in every view that differs

- Draw calls a moving frame: worse in 0 and better in 7 of 7 views, 0.29 to 0.70 times MapLibre's.
- Uniform calls a moving frame: worse in 0 and better in 7 of 7 views, 0.31 to 0.46 times MapLibre's.

### MapLibre's render tests

|  | vmap | MapLibre |
| --- | --- | --- |
| All tests | 1,420 of 1,873 | its own tests |
| Tests of what vmap sets out to draw | 1,414 of 1,778 | its own tests |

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
