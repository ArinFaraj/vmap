# Less garbage while tiles load

[M] is measured, [R] read in the source, [J] judged.

## Why

The tile workers share one heap with the map, so Dart stops the map too when it
collects what they threw away [R]. In the longer run in review-drawing.md the
slowest frames were mostly those a collection fell in.

## Result

A profile build on Linux, the default light style, a turn of the map with its
tiles still to be built, old and new code by turns. New York three runs each,
Paris over hills two [M].

| | New York, before | after | Paris over hills, before | after |
| --- | --- | --- | --- | --- |
| Short-lived memory made | 327 MB | 155 MB | 849 MB | 210 MB |
| Collections | 52 to 54 | 30 to 31 | 133 to 139 | 81 to 87 |
| Time they took in all | 175 to 208 ms | 123 to 136 ms | 367 to 401 ms | 299 to 327 ms |
| The longest one | 7 to 9 ms | 9 to 11 ms | 8 to 11 ms | 9 to 16 ms |

- About 70 MB of New York's are made without any tile loading, by drawing and
  placing labels. What tiles add fell from about 256 to 85 MB.
- **Tiles are built in a third less time** [M]: 19 tiles of both places took
  3.3 s of the workers' time before and 2.2 s now, the best of three runs of
  each tile, and the slowest tile 184 ms, from 353.
- The tiles are the same: 306 of them, built with three styles for the GPU and
  the canvas, some cut from coarser ones, come out equal to the byte [M].

## What it does not do

- **A single pause is not shorter.** Its length depends on what is still in use,
  not on what was thrown away. More than half of those left end a collection
  of the long-lived memory, which has to mark all of it.
- Frames hit by a collection do not show the gain here [M]: 1 to 11 of 478 in
  three runs before, 2 or 3 in three after. Too few to tell apart.
- Whether a phone has fewer late frames only a phone can show.

## What made the garbage, and what was done

- **Numbers wrapped one by one.** In compiled code `int.toDouble()`, a `clamp`
  of doubles, a double that a closure changes and `Float32List.fromList` of a
  view each make an object for every number. `real` and `narrowed` in
  typed_buffer.dart, `min` and `max`, and fields do not.
- **Walls of buildings.** Which part of a wall others cover was worked out with
  records and generators, several for every wall. It now runs over two lists
  used again.
- **Tiles cut from coarser ones** were kept as a list for each ring. They are
  now cut straight into the list the next step reads.
- **Triangles.** The `dart_earcut` package makes an object for each corner and
  a list for each polygon. earcut.dart is the same method on typed lists used
  again, and gives the same triangles in the same order: compared over 106,000
  random polygons, with holes and crossing themselves. The package is used only
  by that test now.
- **Large lists** a tile is collected in are kept for the next tile, a megabyte
  at most in each worker.
- **Layers of a tile the style draws nothing of** are no longer read.

Tried and left out: keeping the lists of vertices too, once they were sent. It
saved 5 MB of long-lived memory in a turn and no collection.

## Left

- The labels' part of the 70 MB made without loading.
- A tile's properties, 4 MB in a turn, and strings that group features by paint.

## Checks

- MapLibre's render tests: 1,537 of 1,778, and no test changed beside the code
  before.
- All 137 GPU tests and 907 unit tests; one fails only when run as root.
- `tool/vulkan.sh` with validation layers, and all 27 scenes of
  `tool/browsers.sh` in Chrome.
- `tool/robust.sh` moves, jumps and styles. `fingers` went over its limit for
  memory, 60 MB, by 3 in one run of three; the code before went over by 17 in
  the one run made beside it. What it holds goes up and down by as much from
  round to round.
- Not run: Firefox, WebKit, a Mac, Android, a phone.
