# Hills on the globe

Before this a style with `terrain` was drawn smooth on the globe, and its
hills came up only once the map was flat. They stand on the globe now, and all
the way between the globe and the flat map, as in MapLibre. Hills are still
off until an app asks for them, and the default style asks no server it did
not ask before.

Measured means here: Linux, a software GPU, 1280x800 at 2 pixels a point.
Nothing here was run on a phone.

## How it is drawn

- **The ground** is the flat map's: the same slots of the atlas, the same tiles
  of heights, blended in the same way, and the same grids. `globe_ground.vert`
  puts each corner on the unit sphere, longer by its height over the earth's
  radius, and half way mixes it with where the flat map has it, as MapLibre
  does. A tile at the top or bottom of the world has a fan to the pole.
- **Depth** is real where hills are drawn, near plane to far plane as on the
  flat map. The globe without hills keeps the depth it had, which only tells
  the front of the sphere from its back.
- **Tiles** are chosen by whether the ground between the lowest and the highest
  height in view can be seen, so a mountain past the edge of the sphere is
  there, and so is a valley in front of it.
- **Fog** is mixed in as the ground is drawn, one draw a tile as without it.
- **The camera** stays out of the hills, and the place under a finger is found
  along the line of sight through sphere and heights together. Names and
  markers behind a ridge are hidden by the same line.
- **Sines.** Vulkan lets a GPU's sine be off by 1/2048, three kilometres on
  the globe. `sphere.glsl` works it out exactly.

## What a phone holds back

- What the ground's vertices hand on counts toward the 96 MB a pass may take
  ([phone-gpu.md](phone-gpu.md)). The globe can have a hundred tiles of ground
  in view. Once those drawn take half of that, the rest, which are the
  farthest, get a cell for every eight pixels they cover and no more.
- No pass is split over hills, on the globe or flat: the second image would not
  have their depth, and buildings behind a mountain would show. On the flat map
  a heavy enough frame could be split so before; read, not seen.

## Cost

A moving frame on native, paint on the UI thread. The times move by a quarter
between runs; draws and bytes do not.

| Liberty over the Alps, zoom 10.5, pitch 60 | Globe | Globe with hills | Flat with hills |
| --- | --- | --- | --- |
| Paint, ms | 4.4 | 3.8 | 1.2 |
| Draws | 389 | 65 | 31 |
| GPU textures, MB | 264 | 111 | 103 |
| Tiles held along the path | 93 | 99 | 33 |

- A globe without hills has the draws, uniform binds, indices and textures it
  had before this work, and its paint takes the same time (4.4 ms, 4.6 before).
- With hills the globe needs three times the tiles of the flat map, as it does
  without them: it sees farther. Most of its time is choosing them and placing
  names. The built in style at zoom 4.8 takes 3.1 ms with hills, 1.8 without.

Beside MapLibre GL JS 6.23.1 in Chrome, by the way of `tool/versus.sh`, three
runs; vmap / MapLibre:

| | Globe with hills, zoom 10.5 | Half way, zoom 11.5 | Globe, no hills | Flat with hills |
| --- | --- | --- | --- | --- |
| First full picture, ms | 3,028 / 1,531 | 3,083 / 1,629 | 2,479 / 1,367 | 1,654 / 1,169 |
| Moving frame, the map's own code, ms | 5.1 / 4.7 | 4.8 / 4.5 | 3.3 / 4.8 | 2.0 / 3.0 |
| Draw calls a moving frame | 64 / 93 | 67 / 69 | 157 / 451 | 31 / 68 |
| GPU buffers, MB | 151 / 14 | 123 / 10 | 138 / 13 | 28 / 9 |
| GPU textures and frame buffers, MB | 149 / 148 | 150 / 138 | 69 / 35 | 142 / 119 |

So a moving frame is about even, and the first picture and the buffers of tiles
are behind, with hills as without. The buffers have been halved since:
[globe-tiles.md](globe-tiles.md).

## Against MapLibre's pictures

`projection/globe/terrain/fog` passes now, and none that passed fails. Three
tests cannot pass: `vertical-perspective`, `fog-transition` and
`symbol-circle-zoom-10`. Their expected pictures were drawn by a software GPU
whose sine is rough, which moves ground close by some pixels. Measured: with an
exact sine put into MapLibre's own shader the two maps agree there.

Two things are better than the reference: the sky's lower colour goes on where
ground lower than the middle of the map ends short of the horizon, on the flat
map too, where MapLibre leaves a strip of the page showing; and the built in
style's haze waits until the horizon is no longer space.

## Checks

- `test/globe_hills_gpu_test.dart` draws towers, a route, moving things and an
  app's own layer over hills on the flat map and on the globe, and compares.
  `marker_ground_gpu_test.dart` and `gesture_ground_gpu_test.dart` have globes
  with hills for markers, taps, drags and pinches.
- `tool/vulkan.sh`, `tool/robust.sh` (moves, jumps, fingers, styles) and
  `tool/browsers.sh` in Chrome pass, and in Firefox its scenes with hills, a
  globe, models or things that move. One scene is new, `globe-hills`.

## Left

- A phone, and Safari.
- A star can show faintly through the ground half way to the flat map. Older
  than this.
- A pinch across a whole zoom moves the ground under the finger where a source
  has other heights at the next zoom, on the flat map as well. In real tiles
  that is about a pixel (judged).
