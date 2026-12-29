# What changed in flutter_scene, Flutter GPU and MapLibre

Read on 2026-12-26: flutter_scene 0.25.1, Flutter up to master after 3.50.4,
MapLibre GL JS 6.23.1 and its main branch. [M] was measured, [R] read in the
source, [J] judged.

## What vmap shares with flutter_scene

One folder, `lib/src/gpu/gpu_shim/`, 8,700 lines copied from flutter_scene
0.24.4: Flutter GPU's API over WebGL2, for the web [R]. On a phone or desktop
it only passes Flutter GPU on. The map renderer is vmap's own, so new features
of flutter_scene's renderer (shadows, sorting, compute) do not reach vmap, and
its fixes to the WebGL2 layer do.

## Ranked

| | What changed | What vmap gains | Cost and risk | State |
| --- | --- | --- | --- | --- |
| 1 | Flutter GPU [encodes and submits on the raster thread](https://github.com/flutter/flutter/pull/194882) (after 3.50.4) | the UI thread's slowest frames, the goal still missed | none in vmap: it comes with the app's Flutter. Not measured | wait for the release |
| 2 | MapLibre holds [less texture memory](../../versus-maplibre.md) than vmap on the web | 14 to 165 MB a map [M] | web only; pictures the same [M] | done |
| 3 | flutter_scene [recovers a lost WebGL context](https://github.com/bdero/flutter_scene/commit/228a6129); [MapLibre](https://github.com/maplibre/maplibre-gl-js/pull/8491) rebuilds after lost workers too | a map that stayed on the slow canvas until the page was loaded again | small; tried in Chrome only | contexts done, workers open |
| 4 | Flutter GPU [state set again is ignored](https://github.com/flutter/flutter/commit/b0868b355b), [bindings cached](https://github.com/flutter/flutter/commit/f538bd753d), [pipeline state plain data](https://github.com/flutter/flutter/pull/197190) | less time a draw call [J] | none in vmap | comes with 3.50 and later |
| 5 | MapLibre [covers the screen once](https://github.com/maplibre/maplibre-gl-js/pull/9436) for sources alike, with [fewer allocations](https://github.com/maplibre/maplibre-gl-js/pull/9435) | less garbage a frame on the UI thread [M] | small; the garbage was vmap's own, not in the cover alone | done |
| 6 | Flutter GPU [narrow vertex formats](https://github.com/flutter/flutter/pull/198089) (after 3.50.4) | smaller tiles on the GPU [J] | a higher least Flutter, new shaders | proposal |
| 7 | Flutter GPU [BindingSet](https://github.com/flutter/flutter/commit/4d5c68ba9a) (3.50) | fewer calls a draw [J] | a higher least Flutter than 3.47.1, or two paths | proposal |
| 8 | flutter_scene's WebGPU backend | nothing yet: it copies each frame, and needs shaders compiled a second time [R] | large | leave |

MapLibre changes vmap has already [R]: point labels outside a tile are
[skipped](https://github.com/maplibre/maplibre-gl-js/pull/8535) before their
glyphs are asked for, and a layer with nothing to draw gets
[no clipping mask](https://github.com/maplibre/maplibre-gl-js/pull/9447).
flutter_scene fixes that do not touch vmap [R]: its
[leak of wrapped images](https://github.com/bdero/flutter_scene/commit/fbf351cb)
on OpenGL ES, as vmap never makes a texture of an image, and the reuse of
uniform buffers, as vmap has its own.

## Texture memory on the web

Textures and drawing buffers in Chrome, 1280 by 800 at ratio 2, software GPU,
MB, one run each [M]:

| View | Before | After | MapLibre |
| --- | --- | --- | --- |
| zurich-flat | 173 | 72 | 35 |
| erbil | 88 | 72 | 37 |
| paris-tilted | 173 | 75 | 37 |
| globe | 187 | 93 | 33 |
| zermatt | 326 | 161 | 132 |

- Three screen size textures for the text of the first frames were kept for
  good, and with them the texture the frame is drawn in, as a frame that is
  read as an image cannot be drawn in the canvas.
- The stencil of the terrain and globe atlas took 4 bytes a pixel for the 1 it
  uses.
- The memory of the page did not change: 147 to 157 MB against 81 to 84. Chrome
  counts 82 MB of canvases in it, five buffers of the screen's size, against
  35: the map's, the page's and Flutter's own two [J].

## A lost context

A browser takes a WebGL context back after a GPU reset, and on phones when it
needs the memory. All in it is gone. vmap reported an error and drew on the
canvas from then on. Now it puts a new context on a new canvas, loads its
shaders and asks for its tiles again. The browser is asked seven times over
about 13 seconds, and a map that loses four contexts in a minute gets the canvas
as before.

Taken away by `WEBGL_lose_context` in Erbil, Zermatt with shade and the globe,
the map is whole again within three seconds in the first two and the same as
before to 0.1% of the pixels in all [M]. Not tried: Safari, Firefox, a phone.

## Garbage on the UI thread

The slowest frames on the UI thread are partly garbage collections, which come
sooner the more objects a frame makes. Compiled Dart makes an object of a number
that is handed to a closure or to a function with named arguments, put in a
record, or compared with `compareTo`. Label placing, the tile cover and the draw
loop did so thousands of times a frame.

Objects of the map in one moving frame, 1280 by 800, profile build on Linux,
means of 80 to 344 frames without a collection [M]:

| View | Objects before | after | KB before | after | Numbers before | after |
| --- | --- | --- | --- | --- | --- | --- |
| zurich-flat | 10,000 | 7,400 | 255 | 197 | 6,140 | 4,100 |
| zurich-flat, no labels | 3,000 | 2,000 | 101 | 71 | 530 | 310 |
| erbil | 7,800 | 6,200 | 189 | 152 | 5,470 | 4,230 |

- Tilted Paris went from 6,600 numbers a frame to 5,600, but its frames were not
  the same ones in both runs, so it is only roughly comparable.
- What is left is mostly numbers in the placing of labels, and the 1,000 to
  1,500 pointers Flutter GPU makes for its own calls in a flat view.
- Whether the slowest frames got shorter must be measured on a device [J]: a
  collection is rarer now and not shorter.
- In Chrome the map's own code takes 2 to 7% less time a moving frame, in 8
  turns of old and new code; the first picture did not change beyond the spread
  of the runs [M].

## Proposals

- **Least Flutter version.** Row 1 needs none of it: an app that takes the
  newer Flutter gets the gain. Rows 6 and 7 do, and pay only once most apps are
  on it. Leave the least at 3.47.1 for this release.
