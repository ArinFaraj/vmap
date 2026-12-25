# vmap beside MapLibre

<!-- Written by tool/versus.sh. Change that, not this page. -->

## In a browser: MapLibre GL JS

The same views, style (OpenFreeMap Liberty) and tiles in vmap and in
MapLibre GL JS 6.23.1, in the same browser. Each cell is vmap / MapLibre
and the better one is bold. Less is better in every row but the suite.

|  | zurich-flat | paris-flat | paris-tilted | new-york | erbil | zermatt | globe |
| --- | --- | --- | --- | --- | --- | --- | --- |
| First full picture, ms | 1,695 / **1,233** | 2,539 / **1,924** | **1,985** / 1,987 | 3,108 / **2,096** | 2,500 / **1,443** | 2,011 / **1,278** | 1,476 / **837** |
| The same, with vmap_start.js in vmap's page, ms | 1,521 / **1,233** | 2,400 / **1,924** | **1,964** / 1,987 | 2,964 / **2,096** | 2,323 / **1,443** | 1,946 / **1,278** | 1,392 / **837** |
| Moving frame, the map's own code, ms | **3.5** / 6.7 | **3.4** / 5.2 | **3.5** / 8.8 | **5.3** / 10.6 | **3.6** / 6.4 | 4.0 / **3.7** | 3.2 / **2.0** |
| Moving frame, all work on the page's thread, ms | 7.6 / **7.5** | 7.2 / **5.9** | **7.5** / 9.5 | **9.4** / 11.4 | 7.5 / **7.2** | 7.9 / **4.7** | 7.8 / **3.1** |
| Moving frame, processor time of all the page's threads, ms | 12.3 / **10.2** | 11.3 / **8.5** | **11.7** / 12.0 | 16.2 / **14.3** | 11.8 / **9.8** | 12.8 / **7.4** | 12.7 / **5.2** |
| Draw calls a moving frame | **138** / 464 | **178** / 508 | **177** / 611 | **418** / 1,050 | **138** / 423 | **45** / 64 | **21** / 49 |
| Uniform calls a moving frame | **191** / 775 | **189** / 707 | **254** / 941 | **547** / 1,782 | **195** / 712 | **72** / 171 | **37** / 95 |
| Thousand indices a moving frame | 493 / **406** | **6,410** / 6,648 | 1,099 / **999** | 5,913 / **1,969** | 1,845 / **1,702** | **1,660** / 3,168 | **753** / 838 |
| KB sent to the GPU a moving frame | **26** / 140 | **21** / 106 | **41** / 286 | **153** / 167 | **30** / 282 | 27 / **16** | 6 / **2** |
| GPU buffers, MB | 4 / 4 | 71 / **59** | **10** / 12 | 65 / **16** | **16** / 17 | 21 / **7** | 5 / **2** |
| GPU textures and frame buffers, MB | 172 / **35** | 72 / **34** | 189 / **37** | 105 / **37** | 72 / **37** | 293 / **132** | 105 / **33** |
| Memory of the page and its workers, MB | 147 / **67** | 157 / **90** | 155 / **82** | 146 / **83** | 140 / **79** | 155 / **70** | 132 / **55** |
| Frames drawn in two seconds at rest | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |

### Where vmap loses in at least one view

- First full picture, ms: worse in 6 and better in 1 of 7 views, 1.00 to 1.76 times MapLibre's.
- The same, with vmap_start.js in vmap's page, ms: worse in 6 and better in 1 of 7 views, 0.99 to 1.66 times MapLibre's.
- Moving frame, the map's own code, ms: worse in 2 and better in 5 of 7 views, 0.40 to 1.60 times MapLibre's.
- Moving frame, all work on the page's thread, ms: worse in 5 and better in 2 of 7 views, 0.79 to 2.52 times MapLibre's.
- Moving frame, processor time of all the page's threads, ms: worse in 6 and better in 1 of 7 views, 0.97 to 2.44 times MapLibre's.
- Thousand indices a moving frame: worse in 4 and better in 3 of 7 views, 0.52 to 3.00 times MapLibre's.
- KB sent to the GPU a moving frame: worse in 2 and better in 5 of 7 views, 0.11 to 3.00 times MapLibre's.
- GPU buffers, MB: worse in 4 and better in 2 of 7 views, 0.83 to 4.06 times MapLibre's.
- GPU textures and frame buffers, MB: worse in 7 and better in 0 of 7 views, 1.95 to 5.11 times MapLibre's.
- Memory of the page and its workers, MB: worse in 7 and better in 0 of 7 views, 1.74 to 2.40 times MapLibre's.

### Where vmap wins in every view that differs

- Draw calls a moving frame: worse in 0 and better in 7 of 7 views, 0.29 to 0.70 times MapLibre's.
- Uniform calls a moving frame: worse in 0 and better in 7 of 7 views, 0.25 to 0.42 times MapLibre's.

### Where the two are even

- Frames drawn in two seconds at rest: worse in 0 and better in 0 of 7 views, no ratio.

### MapLibre's render tests

|  | vmap | MapLibre |
| --- | --- | --- |
| All tests | 1,423 of 1,873 | its own tests |
| Tests of what vmap sets out to draw | 1,417 of 1,778 | its own tests |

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
