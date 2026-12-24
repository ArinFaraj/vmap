# Engine review: from a tile to a frame

Reviewed at `cbf9baa` on 2026-12-24, against MapLibre GL JS 6.23.1
(`ba1bab19`) and MapLibre Native (`3541dcac`). No engine code was changed.

Each claim is marked **measured** (run for this review), **read** (in the
source or page linked) or **judged**.

## Result

- **Keep the design.** One vertex stream per tile, drawn in few calls with a
  table of paint slots, is better than MapLibre's one draw per layer per tile:
  167 draws and 772 WebGL calls a frame where MapLibre makes 489 and 2,470 on
  the same view (measured). No part needs to be thrown away.
- **Labels are the main cost of a frame.** They take half to three quarters
  of the engine's time on moving city and terrain views, and four fifths of the
  bytes written on the two views checked (measured).
- **Geometry is about three times too big.** Loading one city view uploads
  87 MB where MapLibre uploads 29 MB (measured).
- **In Chrome, vmap's own work is not what puts MapLibre ahead.** Without the
  step that hands the frame to the page, the engine takes 2.4 to 3.2 ms a
  frame on a tilted city and MapLibre 3.0 to 3.6 (measured). What is left looks like a fixed cost a frame for
  presenting. Which part of it matters needs a race on a real GPU.
- **The first full picture on the web takes 2.1 s where MapLibre takes 0.7 s**,
  from a local server (measured).

## The five changes that would matter most

| | Change | Numbers behind it | Risk |
| --- | --- | --- | --- |
| 1 | Keep label glyphs on the GPU between placements; write only one small record per label a frame | Flat city, zoom 16, moving: 2.5 ms, 293 KB written and 2.4 MB of Dart heap a frame; with no symbol layers 0.9 ms, 41 KB and 0.2 MB. That is the ceiling of the gain | High: label placement decides much of the picture |
| 2 | Smaller vertices and indices | Ten city tiles hold 74.5 MB. Buildings at 24 bytes a vertex (tried, picture unchanged) make it 50.5 MB. Fills and lines at 16 bytes and 16 bit indices would make it about 38 MB (calculated) | Low to medium |
| 3 | A faster way from download to picture on the web | Last tile downloaded at 0.6 s, tiles still arriving from the workers at 1.5 s, picture done at 2.1 s | Medium |
| 4 | Cheaper presenting in Chrome | On MapLibre's side of the race a frame is 2 to 3.5 ms shorter whatever the view (table below). Leaving the frame in a page canvas took the engine's main thread time from 8.1 to 2.4 ms here, but the time from frame to frame did not improve on this software GPU | Medium: decide by a race on a real GPU first |
| 5 | Fewer draws and binds | On the flat city at rest 61 of 194 draws are fill outlines, holding 1% of the indices, and each draw binds 2.3 uniform blocks | Low |

Change 1 helps every platform. Change 2 helps memory and loading everywhere,
and part of change 3. Changes 3 and 4 are for the web. Change 5 matters most
on OpenGL ES phones (judged).

## What was measured

OpenFreeMap's Liberty style over OpenMapTiles data of Zurich, 1280 by 800
logical pixels, with terrain from terrarium tiles. Raster layers were left
out. The camera pans and turns a little every frame. The native build is a
Linux profile build on Impeller's OpenGL ES backend, at a pixel ratio of 2.

Globe data was only complete for one tile per zoom, so that tile was repeated
in the others: its counts are roughly right and its picture is not.

### Native, per frame, moving

| View | Draws | Uniform binds | Triangles | Written | Engine time | Labels in it |
| --- | --- | --- | --- | --- | --- | --- |
| City, flat, zoom 14 | 177 | 403 | 1.36 M | 260 KB | 2.6 ms | 1.7 ms |
| City, flat, zoom 16 | 144 | 364 | 0.17 M | 293 KB | 2.5 ms | 1.8 ms |
| City, zoom 16.5, pitch 60 | 189 | 476 | 0.25 M | 413 KB | 2.9 ms | 1.9 ms |
| City, zoom 15.7, pitch 72 | 322 | 769 | 1.08 M | 306 KB | 3.3 ms | 1.6 ms |
| Terrain, zoom 13, pitch 60 | 52 | 118 | 0.43 M | 235 KB | 2.7 ms | 2.0 ms |
| Globe, zoom 1.6 | 20 | 41 | 0.21 M | 22 KB | 0.5 ms | 0.2 ms |

All measured. Triangles leave out glyph quads. Times are CPU time on a
2.3 GHz server core and only compare with each other. Each frame was one
render pass. At rest the terrain view redraws none of its drape.

Dart heap allocated by one frame (measured, median of 25):

| View | At rest | Moving | Moving, no symbol layers |
| --- | --- | --- | --- |
| City, flat, zoom 16 | 0.92 MB | 2.39 MB | 0.22 MB |
| City, zoom 16.5, pitch 60 | 0.93 MB | 1.81 MB | 0.28 MB |
| Globe | 0.16 MB | 0.20 MB | not run |

At 120 frames a second the moving city makes 220 to 290 MB of garbage a
second.

### Tiles (measured)

| | Ten tiles, zoom 14 city | Densest tile |
| --- | --- | --- |
| Fill and line vertices, 24 bytes each | 717,085 (17.2 MB) | 122,415 |
| Building vertices, 52 bytes each | 857,551 (44.6 MB) | 124,339 |
| Indices, 32 bit | 12.7 MB | 2.0 MB |
| Build time in the worker | 563 ms | 65 ms |
| of which copying into the final stream | 142 ms | 17 ms |

Buildings are 60% of the vertex and index bytes. Repeating geometry for each
layer that shares it, a doubt going in, costs little in Liberty: from nothing
on city tiles to 20% at zoom 13.

### Web against MapLibre GL JS, per frame, moving (measured)

| View | | Draws | WebGL calls | Buffer bytes |
| --- | --- | --- | --- | --- |
| City, flat, zoom 14 | vmap | 167 | 772 | 262 KB |
| | MapLibre | 489 | 2,470 | 83 KB |
| City, zoom 16.5, pitch 60 | vmap | 168 | 868 | 428 KB |
| | MapLibre | 620 | 3,142 | 215 KB |
| City, zoom 15.7, pitch 72 | vmap | 292 | 1,393 | 318 KB |
| | MapLibre | 885 | 4,532 | 210 KB |
| Terrain | vmap | 48 | 311 | 208 KB |
| | MapLibre | 89 | 1,183 | 67 KB |
| Globe | vmap | 20 | 129 | 25 KB |
| | MapLibre | 32 | 220 | 2 KB |

vmap draws fewer times and writes 1.5 to 11 times the bytes, nearly all of it
glyphs.

## Why MapLibre GL JS is still ahead in Chrome, uncapped

The [changelog](../../../CHANGELOG.md) for 0.30.0 has the race on a Mac with
the frame rate uncapped. Turned from frames a second into milliseconds a frame:

| View | vmap | MapLibre | Gap, about |
| --- | --- | --- | --- |
| Erbil, tilted | 5.8 to 6.7 | 3.4 to 4.4 | 2.3 |
| Flight | 4.9 to 5.0 | 2.7 to 2.8 | 2.2 |
| Manhattan | 7.4 to 8.9 | 5.9 to 6.1 | 2.1 |
| Globe | 5.2 to 5.8 | 2.0 | 3.5 |

The gap is about the same for the heaviest view and the lightest. A cost of
drawing the map would grow with the map, so most of it is a fixed cost for
each frame (judged from those numbers).

What was measured here, main thread milliseconds a frame, with the draw calls
themselves turned off so the software GPU does not hide the rest:

| | Empty map | Globe | City, pitch 60 |
| --- | --- | --- | --- |
| MapLibre, its render call | 0.2 | 0.4 | 3.0 to 3.6 |
| vmap, engine paint | 4.8 to 5.1 | 4.1 to 4.5 | 8.1 to 10.5 |
| vmap with the frame left in a page canvas | 0.1 to 0.2 | 0.4 to 0.7 | 2.4 to 3.2 |
| Flutter's own frame around it | 0.6 | 0.6 to 0.7 | 0.7 to 0.9 |

Ranges are over two to four runs, some with the profiler on.

- In Chrome vmap draws off the page and takes each frame out with
  `transferToImageBitmap`
  ([presenter.dart](../../../lib/src/gpu/gpu_shim/web/webgl/presenter.dart)).
  Here that call is 7.4 of the 10.5 ms in the profile. It is a read back on a
  software GPU, so its share is much smaller on a real one; how small was not
  measured. A bare WebGL page shows the same: 2.7 ms at 1280 by 800 and
  15.8 ms at 2560 by 1600 for the bitmap, 0.01 to 0.02 ms for a page canvas.
- Leaving the frame in a page canvas, as Safari and Firefox already do, was
  tried by a one line switch. The engine's time fell to MapLibre's level. The
  time from frame to frame did not: 10.0 ms before, 11.6 after. The work moved
  off the main thread's script into the browser's own. The switch also adds a
  copy a frame, from a texture to the canvas, which a finished version could
  avoid (read).
- Drawing the map without a Flutter frame was tried too, and changed nothing
  that could be measured. As tried it also broke the idle signal. Dropped.

So the answer has two parts. The engine's own work is level with MapLibre's,
and change 1 would put it below. The rest is presenting: the bitmap, Flutter's
second canvas laid over the map, and Flutter's frame. The next step is one race
with `tool/web_race.mjs uncapped` on a real GPU between the build of today and
the page canvas build. If the page canvas wins, change 4 is small. If not, the
cost is in having two canvases, and capped at the screen's rate it does not
show.

## Part by part

| Part | Verdict | Reason | Gain | Cost and risk |
| --- | --- | --- | --- | --- |
| Loading, retries, calling tiles off | Keep | Works as MapLibre's does, with a lead from where the camera is going | | |
| Disk cache | Rework | Tiles never expire and the folder has no size limit (read, [tile_store.dart](../../../lib/src/tiles/tile_store.dart)) | Bounded storage; updated tiles are seen | Small, low risk |
| Decoding | Keep | 19 of 563 ms on ten city tiles, the rest read as features are used (measured) | | |
| Workers | Rework | Each source starts its own two, and each compiles the whole style (read, [worker.dart](../../../lib/src/tiles/worker.dart)). MapLibre shares one pool. One worker instead of two made the last download 0.9 s later; four did not finish sooner (measured) | Fewer isolates and less start-up with several sources; Liberty has one source, so no gain there | Medium: cancelling and feature states are per source |
| Tessellation | Keep | Correct in the render suite; the globe's extra cuts give fewer indices than MapLibre's, 608,000 to 677,000 (measured) | | |
| Tile stream assembly | Rework | Meshes are built, then copied into the stream: 25% of build time in the city and 67% on terrain views (measured) | Up to that share of build time | Medium, with change 2 |
| Vertex and index formats | Rework | Change 2 | 74.5 to about 38 MB for ten tiles | Low to medium |
| Buffer heap | Keep | Slabs with uploads in pieces avoid allocation in a frame. All of it is host visible; device memory may be faster on desktop cards | Unknown | Needs a desktop GPU |
| Pipelines and shaders | Keep | 3 to 8 pipeline changes a frame (measured) | | |
| Passes | Keep | One pass a frame. MapLibre draws opaque fills front to back first; that would break up the one draw per tile | Less overdraw, unknown | Needs a phone |
| Clipping by stencil | Keep | A square per tile and source, about 9 to 40 cheap draws | Small | |
| Draws and binds | Rework | Change 5 | 61 of 194 draws | Low |
| Drape for terrain | Keep, one fix | Slots kept between frames work: 52 draws moving. The second atlas, for layers drawn whole at an opacity, is made even when no layer needs it, up to 67 MB (read, [terrain_drape.dart](../../../lib/src/gpu/terrain_drape.dart)) | Up to 67 MB | Very small |
| Tile cover and levels | Keep | Same rule as MapLibre; computed every frame, but with labels off the whole frame is under 1 ms (measured) | | |
| Cross-fade between tiles | Keep | Draws the map twice while tiles fade (read). MapLibre does not fade vector tiles | | Watch on slow phones |
| Label placement | Rework | A new round starts every 90 ms while moving ([labels.dart](../../../lib/src/labels/labels.dart)), so it runs in nearly every frame at 1.0 ms. MapLibre waits out its fade, 300 ms. Only the placing is cut into slices: collecting and sorting is not | Near 1 ms on most moving frames | Medium: labels settle later |
| Label drawing | Rework | Change 1 | See above | High |
| Camera | Keep | Nothing found | | |
| Frame scheduling | Keep | Shows the last frame moved to the new camera when the GPU is behind, which MapLibre has no match for | | |
| Memory limits | Keep | Capped heap and tile cache. With change 2 the same cap holds twice the tiles | | |
| Start-up and warm-up | Keep | See below | | |
| Presenting on the web | Test, then decide | Change 4 | 2 to 3.5 ms a frame at most, uncapped | Medium |
| Canvas renderer | Keep frozen | See below | | |

## Notes on the five changes

**1. Labels.** All glyphs on screen are written again each frame: about 1,700
quads of 128 bytes on the flat city, each drawn twice, for the halo and the
letter. MapLibre GL JS keeps a tile's glyphs in fixed buffers of 28 bytes a
corner, writes a fade value after a placement, and moves only names along lines
on the CPU ([symbol_attributes.ts](https://github.com/maplibre/maplibre-gl-js/blob/ba1bab19/src/data/bucket/symbol_attributes.ts)).
The plan in [performance-plan.md](../../performance-plan.md) step 1 is right and
only its first part, road names, is done. Names along roads that turn with the
camera are the hard part.

**2. Geometry.** Buildings went from 13 floats a vertex to 6 on the experiment
branch. The upload for the flat city fell from 77 to 53 MB. On the two views
compared, at most 0.001% of pixels differed by more than 8 of 255. Of the 54
fill-extrusion render tests 43 pass today and 41 did in the experiment; both
lost tests use patterns, whose coordinates it left out, so patterned buildings
need a second format. MapLibre uses 12 to 16 bytes. Packing has to stay in
floats for now: a shader with whole number inputs failed to compile on the
OpenGL ES backend (measured), most likely because the bundle is built for
OpenGL ES 2 by default (judged). The shader package can build
for ES 3 instead (`glesLanguageVersion`, read in flutter_gpu_shaders 0.5.1),
which would allow about 12 and 20 bytes but would drop ES 2 devices (judged,
not tried).

**3. Loading on the web.** Style at 0.35 s against 0.2, and the last download
at 0.6 s against 0.33. Then the workers take until 1.5 s to send ten tiles, and
the fades end at 2.1 s. The time inside the workers was not profiled in the
browser; do that first.

**5. Draws.** Outlines can go into the tile's stream as thin lines, in the
right order, so a tile is no longer split at every outlined fill. Then the
tile's frame block and slot block can be bound as one set (next section).

## What Flutter GPU offers that is not used

Read in Flutter 3.50.4's `flutter_gpu` package and the issues linked.

| Feature | Worth it here |
| --- | --- |
| `BindingSet` | Yes, native, with change 5. Impeller copies a binding's metadata on each draw, and sets avoid it. Another project reports 16.2 to 9.6 microseconds a draw on a Mali phone ([#190396](https://github.com/flutter/flutter/issues/190396)) |
| 16 bit indices | Yes. Half of 12.7 MB for ten tiles. Tiles over 65,535 vertices need two draws |
| `uint32` vertex inputs | Only with ES 3 shaders, as above |
| Region copies from a buffer to a texture | Maybe, for glyphs and sprites added to an atlas |
| Buffers in device memory | Test on a desktop card |
| Texture arrays | No use found |
| Mip levels | A question for the picture review |

Not there yet: 8 and 16 bit vertex formats
([#186309](https://github.com/flutter/flutter/issues/186309), open), compute and
indirect draws ([#188474](https://github.com/flutter/flutter/issues/188474)),
and making a pipeline ahead of its first draw
([#194118](https://github.com/flutter/flutter/issues/194118), in progress).

## Shader warm-up

The branch `text-pipeline-later` is already merged, in 0.30.2, and has been
developed further since: the map's pipelines in the first frame, a warm-up draw
in the second, the text in the third (read, and covered by
`test/gpu_map_gpu_test.dart`). The branch can go. When #194118 lands, it
replaces the warm-up draw.

## Is the canvas renderer worth its cost?

Yes, frozen as it is. Its own files are 1,272 lines, 2% of the library, and
have not changed since 2026-11-16. The canvas label code beside it, up to
1,420 lines, is partly shared: the GPU renderer shows labels with it for its
first two frames. It is the only way a map draws on Android 9 and older, on
Vivante GPUs and in browsers without WebGL2
([platform-support.md](../../platform-support.md)).

The reason of tests is gone: `flutter test` now runs Flutter GPU on Linux. The
tests in two files that ask for the canvas can move to the GPU one by one.
Remove the renderer when the platforms it serves are dropped, not before.

## Checks

- Render suite with `--gpu`: 1,399 of the 1,519 tests that must pass do; the
  floor is 1,391. Eight tests listed as exceptions now pass: the three
  `icon-halo-color` tests `multiply`, `opacity` and `property-function`,
  `icon-overlap/always`, `icon-overlap/cooperative`,
  `icon-pixelratio-mismatch/default`, `sprites/2x-screen-1x-icon` and
  `symbol-z-order/pitched`.
- GPU tests: all pass.
- The experiments and scripts are on `overhaul/engine-experiments`, which is
  not meant to be merged.

## Not checked

- Any real GPU. Needed for: the web race with a page canvas, overdraw and
  tile memory on phones, device memory on desktop cards, uniform binding cost
  on Android, and all frame rates.
- Metal and Vulkan. Native counts come from the OpenGL ES backend; draw calls
  and bytes are the same there, driver cost is not.
- A complete globe, dense cities other than Zurich, styles with several vector
  sources, and right-to-left text.
- MapLibre Native was read, not run. It joins the uniforms of a layer in one
  buffer on Metal, Vulkan and WebGPU
  ([layer_ubo.hpp](https://github.com/maplibre/maplibre-native/blob/3541dcac/include/mln/shaders/layer_ubo.hpp)),
  uses the same small vertices as GL JS, and places all labels in one go
  rather than in slices.
