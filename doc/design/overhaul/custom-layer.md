# Fewer binds and an app's own layers

Measured on 2026-12-26 on Linux and in Chrome, both on a software GPU: counts
and memory compare, times say nothing about a phone. [M] was measured, [R] read
in the source, [J] judged.

## An app's own layers

`package:vmap/custom_layer.dart` lets an app draw with Flutter GPU inside the
map's pass. A layer extends `VmapCustomLayer` with `load`, `prepare`, `draw`
and `unload`, and is given to `VmapEngine.customLayers`.

- It is drawn under a style layer it names, or over the buildings and under the
  labels. The pass has the map's depth, so buildings and raised ground hide it
  and it hides them.
- A frame gives it a matrix from metres around a place to clip space
  (`matrixAt`), the height of the ground, the style's sun, the sample count and
  uniform memory. The matrix starts at the place itself and not at the
  world's corner, so it stays exact at any zoom, on the globe too.
- After each layer the map sets back what it left in the pass, so a layer
  cannot spoil the map's own state.
- One set of names serves native and web: the web's are the WebGL2
  implementation behind the same API.
- Over raised ground and on the globe, flat style layers are a texture on the
  ground. A custom layer that names one of them is drawn over all of them.
- A map with a custom layer is multisampled natively, as a tilted one with
  buildings is. The web never is.
- The canvas renderer does not draw custom layers.

`bench/lib/custom_layer.dart` is 98 lines: a turning, lit box in a street of
Paris that stands behind one building and in front of another. Seen so natively
and in Chrome [M].

## Fewer draws and binds

A moving frame of the fixed views, native, before and now [M]:

| View | Draws | Uniform binds |
| --- | --- | --- |
| zurich-flat | 142 to 94 | 237 to 167 |
| paris-flat | 200 to 114 | 224 to 120 |
| paris-tilted | 95 to 95 | 200 to 163 |
| new-york | 159 to 159 | 303 to 257 |
| erbil | 73 to 73 | 156 to 131 |
| zermatt | | 88 to 87 |
| globe | | 41 to 41 |

In Chrome, against MapLibre GL JS 6.23.1 on the same views [M]:

| View | Draws | MapLibre | Uniform calls | MapLibre |
| --- | --- | --- | --- | --- |
| zurich-flat | 138 to 92 | 471 | 191 to 121 | 787 |
| paris-flat | 195 to 100 | 508 | 207 to 93 | 708 |
| paris-tilted | 174 to 128 | 621 | 250 to 166 | 956 |
| new-york | 441 to 246 | 1,067 | 575 to 322 | 1,810 |
| erbil | 138 to 79 | 423 | 195 to 110 | 713 |
| zermatt | 45 to 45 | 64 | 73 to 73 | 171 |
| globe | 22 to 22 | 49 | 37 to 37 | 95 |

Aimed at were 250 draws and 300 binds in New York. Native meets both, Chrome
the draws only. Counts move by about 3% between runs. The buffers of flat
Paris read 62 to 84 MB in Chrome, old and new alike, by which tiles the move
had fetched when they were counted. Frame times moved as MapLibre's did on the
same machine, so no gain or loss can be told from them.

- **Outlines among the fills.** MapLibre draws a fill's smooth edge as lines of
  one pixel, a draw of its own for each layer and tile. A layer with at most
  512 outline points in a tile now has its edges in the tile's stream as quads
  after its triangles, and needs no draw of its own. Larger ones keep the
  lines: the quads would cost more memory than the draw is worth. Patterned
  fills, fills cut for the globe, and tiles that would need 32 bit indices for
  it keep them too.
- The shader fades an edge as the reference does, by the distance on the screen
  to a position interpolated with perspective. That thins long edges on a
  tilted map, in MapLibre too.
- **One uniform block for a tile of buildings** in place of three.
- **`BindingSet`** was left out. It came with Flutter 3.50, and vmap takes 3.47.1.

Ten tiles of Paris hold 62.2 MB on the GPU, from 61.7. Textures are the same.
The Dart heap a moving frame, tilted Paris, is 213 KB, from 198. The fixed views
differ from before in at most 0.015% of the pixels, Zermatt with hillshade in
0.36 to 0.83% [M].

The heap count of the fixed views was the median of single frames. The heap is
counted in pieces, so equal frames read 125 KB and 243 KB by turns, and the
median fell on either. It now counts two frames together.

## Hillshade in a shader

Hillshade lit from the screen's side was a picture per tile, made again as the
map turned. It is now a fragment shader over the slopes of the tile, so it
follows every frame, and new paint shows in the same frame where it took 230 ms.
Processor time a tile, once its slopes are known, fell from 8 to 13 ms to 0.25
ms, and a tile holds 266 KB in place of 399 [M]. Lit from the map's side it is
still a picture. There a tile holds 266 KB and 133 KB more while in view.

## Order on the globe

On the globe without raised ground, rasters lay under every vector layer. If the
style shows a raster or a background above a vector layer, all flat layers are
now drawn into the atlas in the style's order. Other styles draw as before.

## The render tests

1,420 of 1,778 in scope pass on Linux, 1,418 before, none lost [M]. New are
`hillshade-zoom/rounded` and
`runtime-styling/hillshade-array-property-mismatch`. The goal of 1,510 is not
met: nothing in this step was aimed at the tests that fail for other reasons.

## Not checked

- Phones: the joined edges, which read the shader's derivatives, the first
  frame of the hillshade shader, and frame times.
- Safari and Firefox.
