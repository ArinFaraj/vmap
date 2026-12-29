# Memory and the UI thread

Step 2D of round 2. [M] was measured, [R] read in the source, [J] judged.

## Result

Four cores, a software GPU on OpenGL ES, 1275 by 1098 pixels, 400 frames a
run, builds run in turns, 4 to 6 runs of each. Mean, with the lowest and
highest run [M]. "Before" is the joined round 2 at 40d2181. Four of the six
runs after are of 7ac5f08, two of the last state.

| Move | | Before | After |
| --- | --- | --- | --- |
| Tilted New York | engine time a frame, ms | 2.08 (1.71 to 2.49) | 1.10 (0.91 to 1.36) |
| | p99 of it, ms | 5.22 (3.75 to 8.04) | 2.48 (2.01 to 3.19) |
| | UI thread processor time a frame, ms | 3.03 | 1.96 |
| | draws, uniform binds a frame | 317, 718 | 124, 239 |
| Tilted Erbil | engine time a frame, ms | 1.95 (1.60 to 2.34) | 1.32 (1.12 to 1.57) |
| | p99 of it, ms | 5.34 (4.28 to 6.92) | 3.28 (2.59 to 4.38) |
| | UI thread processor time a frame, ms | 2.88 | 2.18 |
| | draws, uniform binds a frame | 224, 600 | 151, 302 |
| Flat zoom | engine time a frame, ms | 1.26 (1.00 to 1.58) | 1.13 (0.92 to 1.35) |
| | p99 of it, ms | 5.52 (3.10 to 9.35) | 2.69 (1.92 to 3.50) |
| | UI thread processor time a frame, ms | 2.06 | 1.94 |
| | tile workers, ms a frame | 1.93 | 1.12 |
| | draws, uniform binds a frame | 93, 220 | 93, 146 |

- The goal of 2 ms at p99 is not met on this machine. The processor here is
  slower than a desktop's: the build before this step read 2.1 to 4.0 ms on
  one and 5.2 to 5.5 here, which would put it near 1 to 2 ms there [J].
- The flat zoom gained little on the UI thread. Its gain is in the workers
  and in its slowest frames.
- Graphics memory held at the end of a move, without the multisampled
  targets, which need no memory of their own on most mobile and Apple
  GPUs [M]: Erbil 58 to 36 MB, New York 70 to 56, flat zoom 127 to 90.
- The Dart heap is 28 to 50 MB in both builds and was not made smaller. What
  the engine keeps in it is under 10 MB [M]; the rest is the program itself
  and what the profiler reads.
- Process memory says little here: the C heap of the software driver
  fragments, and the same build reads 530 to 1,400 MB. With large blocks
  mapped on their own it reads 387 to 425 MB on the tilted views, 10 to 16
  less than before, and 499 on the flat zoom, 25 less [M].

## Whether joining the steps cost time

No sign of it. The labels step alone and the joined steps, in turns: 2.14
and 2.08 ms on New York, 1.98 and 1.95 on Erbil, 1.30 and 1.26 on the flat
zoom [M].

## Frames after the camera stops

| | Before | After |
| --- | --- | --- |
| New York, built in style | 52 to 55 | 31 to 33 |
| New York, Liberty | 30 | 26 |

18 of them are the fade of the labels. One placement was spread over ten
frames, three times in a row; a map at rest now gives it 3 ms a frame. A
timer that asked for a frame three seconds after a tile was missing no longer
fires once nothing waits. In Chrome both views draw nothing after they say
they are idle [M].

## Chrome

2560 by 1600 pixels, one run [M]:

| | vmap | MapLibre GL JS |
| --- | --- | --- |
| Textures and canvases, Erbil | 72 MB | **37 MB** |
| Textures and canvases, New York | 189 MB (105 with no fade under way) | **37 MB** |
| Buffers, Erbil | **16 MB** | 17 MB |
| Buffers, New York | 65 MB | **16 MB** |
| Page memory, Erbil and New York | 141, 162 MB | **81, 84 MB** |
| Draws a frame, Erbil and New York | **140, 487** | 423, 1,067 |
| Own code a frame, Erbil and New York | **3.0, 4.0 ms** | 4.1, 6.5 ms |

Before this step the textures were 203 MB on Erbil and 287 on New York. Two
canvases, vmap's and Flutter's, are most of the 72 MB [J].

The fix for blank frames when hills go flat came later and leaves the page's
elements as they are. Flutter's drawing worker has held one more texture the
size of the screen since: 88 MB on Erbil, 122 on the globe instead of 105 [M],
that fix being the cause [J].

## What was done

| Piece | Where |
| --- | --- |
| Two frame textures in turn, not three; the images a pass reads and fades from are shared and let go after a second; depth and samples are made when first drawn with | `gpu_frames.dart` |
| A layer's paint is kept while nothing it depends on changes; nothing is bound twice | `gpu_uniforms.dart`, `gpu_map_pass.dart` |
| Multisampled views leave out the outlines that only smooth a fill's edge | `gpu_map_pass.dart` |
| Only the glyph rows that changed are kept in Dart and sent | `sdf_atlas.dart` |
| 4 MB of free buffer room kept ahead, not 12; uniform blocks of 256 KB, not 1 MB | `gpu_buffers.dart` |
| Tiles cut from a deeper zoom's ancestor clip only what crosses the edge, 2.6 times as fast, with the same points in 93,955 features | `tile_slice.dart` |
| Smaller budgets on the move; new labels are drawn the frame after they are placed | `mesh_painter.dart`, `labels.dart` |

## The slowest frames

On a Mac the p99 build was 3.1 to 3.9 ms where the numbers above let expect 1
to 2. They timed the engine's own paint; Flutter counts the whole build. With
that timed here too, two things made nearly all slow frames [M]:

- The end of a label placement. Placing, choosing, sorting and queuing about
  460 labels again fell on one frame, and a second time when new labels were
  drawn. Now each has a frame of its own, up to two frames later, and labels
  the renderer keeps are carried over as they are. What a placement changed
  about them is given to it 24 labels a frame, within about a third of a
  second.
- Garbage collections of 2 to 7 ms, some inside a frame. A frame of Erbil
  allocates about 3,200 small objects; working out the tiles in view made a
  fifth of them, about half of which are gone [J].

| 60 frames a second, software GPU [M] | before | after |
| --- | --- | --- |
| Own paint p99, Erbil | 2.9, 3.0 ms | 1.9, 1.9 |
| Own paint p99, New York | 2.8, 2.6 | 1.8, 2.4 |
| Own paint p99, flat zoom | 3.0, 2.6 | 2.7, 2.4 |
| Whole build p90, Erbil | 2.6, 2.6 | 2.0, 2.0 |
| Whole build p90, New York | 2.4, 2.7 | 2.0, 2.3 |
| Whole build p90, flat zoom | 2.2, 2.1 | 1.7, 1.9 |
| Whole build p99, Erbil | 6.5, 6.5 | 4.7, 7.0 |
| Whole build p99, New York | 8.0, 6.3 | 5.3, 7.6 |
| Whole build p99, flat zoom | 3.9, 4.0 | 3.2, 3.9 |

The whole build's p99 is two or three frames of a run, now nearly all
collections, and swings with where they fall. Collections are not solved.

Processor time in New York is not solved either. The engine's paint takes
about 1.2 ms a frame here, 75 ms a second at 60 frames, so most of the 384 ms
a second measured on a Mac is spent outside it [J]. Which thread spends it
needs a profile there.

## Checks

- Slowest frames: 24 moving frames beside the same ones with every label
  queued again differ at a few labels only: a name that turns over a little
  later, and in New York another choice between labels that crowd [M]. A
  label turned away could lose its icon before its text while it faded; one
  that is kept no longer does [J].

- Render suite, MapLibre 6.23.1, before the last merge: 1,418 in scope on
  Linux and on macOS, floor 1,410 [M].
- All 37 GPU tests and the unit tests pass, but for one that cannot pass
  when run as root [M].
- Pictures before and after: flat maps, the globe and the Matterhorn are the
  same. By more than 8 of 255 differ 0.21% of New York's pixels, 0.08% of
  Paris's and 0.03% of Erbil's, along far shores and fill edges, from the
  outlines left out [M].

## Needs a real device

- Processor time, p99 build and footprint beside the `maplibre` package.
- A Vulkan phone: two frame textures instead of three rest on Flutter
  starting no frame before the one before the last was handed to the GPU, and
  on the GPU finishing its reading of a texture before drawing into it [J].
  Look for flicker or a torn picture in fast moves. The glyph rows are now
  copied by a command buffer.
