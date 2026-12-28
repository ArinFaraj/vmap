# Third review: hills, shadows, names, graphics memory

What came after [review-2.md](review-2.md), c65921f to 7baa42e, was read with a
phone in mind. Three faults were mended. [M] is measured, [R] read, [J] judged.
Nothing here ran on a phone: Linux, a software GPU, Flutter 3.50.4.

## Mended

1. **Buildings over hills could take more than a phone's GPU holds** [M]. Hills
   hide what is behind them by depth, so nothing over them was split into
   several passes, and see-through buildings are drawn twice. Arm keeps 180 MB
   for a pass; vmap aims at 96. Now such buildings are drawn once, apart, from
   the farthest tiles to the nearest, in as many passes as it takes, each with
   the depth of the ground first. The result is laid over the map at the
   layer's opacity.

   The most one pass handed on, by vmap's own count, in MB. Four cities, three
   zooms, tilted up to 60 degrees. The same views of Paris at zoom 14.6, tilted
   60 degrees, in the last two rows.

   | Style over hills | Screen | Before | Now |
   | --- | --- | --- | --- |
   | Liberty, flat | 1080x2400 at 3 | 225 | 101 |
   | Liberty, globe | 1080x2400 at 3 | not run | 101 |
   | Liberty, flat | 1280x800 at 1 | not run | 101 |
   | Built in, flat | 1080x2400 at 3 | not run | 100 |
   | Paris, flat | 1080x2400 at 3 | 222 | 97 |
   | Paris, globe | 1080x2400 at 3 | 382 | 96 |

   Old and new pictures of Paris differ by a trace along edges and in a few
   small walls and roofs. One name was still fading in, in one of the two.
   `test/hills_in_parts_gpu_test.dart` compares both ways on hills, on the globe
   and on the flat map.
2. **One refused read could settle how heights are read for the rest of the
   run** [R]. Where a GPU draws with a loss, heights are read through floats. If
   the GPU refused that once, for want of memory say, all later pictures were
   read from the image itself, the way that can crash on Vulkan. Now it is asked
   again, and only a third refusal settles it. Pictures that arrive together
   also share one search instead of each making their own.
3. **A change of language after a style that failed to compile** could throw
   [R]. No style that does so is known.

## Left as it is, the weightiest first

- **With layers of the app's own beside the buildings, or with several layers
  of buildings, there is no split** [R]. The buildings are then drawn once, not
  twice, from 160 MB on. A very dense city can still go past that in one pass.
- **One tile is never split**, and models are not counted [R].
- **Cost of the split**: up to two more pictures of the screen's size, about 10
  MB each at 1080x2400, and the ground's depth once more for each pass [R]. What
  that does to frame times needs a phone.
- The aim of 96 MB is passed by up to 5, as the count goes by averages [M].

## Read, and no fault found

Raised ground, its grid, depth and fog, on the flat map and the globe; the
light and shadows of buildings; the globe's camera, its choice of tiles, and
places under a finger; vertices shared and paged in 16 bits; the heap of
buffers, the trimming of idle tiles, and what is let go when a map closes;
names in the app's language, in the engine, the styles and the widget. The
canvas renderer and the browsers' own code were not read again.

## Checks

- MapLibre's suite: 1,537 of 1,778, as before.
- Unit tests pass but one, which fails only when run as root. The GPU tests
  pass: one of 122 failed at first, on how a single tile's buildings were
  split, was mended, and passed in a run of its file and the two beside it. The
  tests of `vmap_scene` pass, one being skipped.
- `tool/vulkan.sh` passes.
- `tool/robust.sh`: moves, fingers and styles pass. Jumps
  failed in 13 rounds, holding 112 MB more after the second half. Over 40
  rounds, on the same build, it passes: 582 MB in the middle and 584 at the
  end.
- Not run: browsers, macOS, a phone.
