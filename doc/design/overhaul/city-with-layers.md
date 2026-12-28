# A dense city beside an app's own layers

Routes, moving things, models and other layers of an app are sorted with the
buildings by depth, so they had to share one pass. A phone's GPU keeps all that
a pass's vertices hand on, Arm's at most 180 MB, and over Paris that went past
it. From 160 MB on the buildings were drawn solid, so they popped up instead of
coming in. The same held for a style with several layers of buildings.

[M] is measured, [R] read. Measured on Linux with a software GPU, Flutter
3.50.4. Nothing here ran on a phone.

## How it is drawn now

Past the 96 MB vmap aims at in a pass:

1. The buildings are drawn apart, once, from the farthest tiles to the nearest,
   in as many passes as it takes, as they are without an app's layers.
2. In the map's own pass their depth alone is drawn (`stand.vert`). A vertex
   then hands on 16 bytes, not 80. The stencil notes where a building stands
   before all that is there: the ground, a thing under the buildings, another
   layer of buildings.
3. The picture is laid over the map there, at the opacity the buildings have.
4. What the app draws next is hidden by that depth, as before.

## Result

Most that one pass handed on, by vmap's own count, in MB [M]. 1080x2400 at 3
pixels a point, 300 moving things and a route in each of four cities, three
zooms, tilted up to 60 degrees.

| Style | Before | Now |
| --- | --- | --- |
| Liberty, flat ground | 252 | 100 |
| Liberty over hills | 234 | 101 |
| Liberty over hills, globe | not run | 100 |
| Built in, flat ground | not run | 100 |

- **Same picture** [M]. Paris in Liberty at zoom 14.6, tilted 60 degrees, with
  the things and the route: 0.08% of the pixels differ by more than 8 of 255 on
  flat ground, 1.7% over hills, along edges and in a few walls.
  `test/city_in_parts_gpu_test.dart` compares 400 towers in one pass and in
  several, with layers under and over them, two layers of buildings, hills, the
  globe and smoothed edges: at most 2 bytes in a million differ.
- **No popping** [M]. `test/tilt_gpu_test.dart` tilts a map beside a fleet where
  the buildings are too much for a pass even once. Without the change the
  picture jumps by 143 of 255 in a frame; with it the test's limit of 28 holds.

An app whose style comes from a server was also told that its layers cannot be
drawn, before the style had come. That is mended.

## Left

- Buildings with a pattern or an opacity each are not split, as each pixel
  takes the nearest wall alone [R]. Nor is a single tile.
- What an app's own layers hand on is not counted [R].
- Each layer of buildings that is split takes up to two more pictures of the
  screen's size, about 10 MB each at 1080x2400, and the buildings' vertices are
  read twice [R]. Frame times need a phone.
- The web draws as before [R].

## Checks

MapLibre's suite 1,537 of 1,778, as before. The 124 GPU tests pass, those of
`vmap_scene` too, and the unit tests but one that fails only when run as root.
`tool/vulkan.sh` passes, and over Paris with layers the validation layers
report nothing new of vmap's own. `tool/robust.sh`: moves and fingers pass. Not
run: browsers, macOS, a phone.
