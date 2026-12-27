# Speed and memory in native apps

What the work since the end of round 2 cost a native app, what was won back,
and what is left. The end of round 2 is 44350fe.

Everything here was measured on Linux, on the software OpenGL ES driver, in a
profile build of a bench app at 2560x1600 and 60 frames a second, over tiles
from a local server. The driver's own drawing was switched off, so the times are
those of Dart, the engine and Flutter GPU. Counts, processor time and
collections compare; none of it is a phone's frame time.

## Result

Nothing a moving map does each frame had become slower. Memory had grown, and
the first full picture was mixed. With the changes below, three runs each, the
middle one, 240 frames of a move over a loaded map:

| View and style | UI thread, ms a frame | Slowest 1%, ms | Draws | Uniform binds |
| --- | --- | --- | --- | --- |
| Erbil, tilted, built in | 1.28 to 1.14 | 3.2 to 1.9 | 86 to 76 | 187 to 85 |
| New York, tilted, built in | 1.28 to 1.20 | 4.1 to 1.6 | 59 to 49 | 135 to 58 |
| Zoom over Erbil, flat, built in | 1.47 to 1.06 | 2.2 to 1.5 | 108 to 28 | 145 to 34 |
| Paris, moved, built in | 1.14 to 0.99 | 4.3 to 1.6 | 56 to 41 | 123 to 46 |
| Globe, built in | 1.10 to 0.89 | 1.2 to 1.1 | 14 to 15 | 21 to 20 |
| Erbil, tilted, Liberty | 1.36 to 1.08 | 2.2 to 1.7 | 115 to 97 | 239 to 109 |
| New York, tilted, Liberty | 1.33 to 1.01 | 1.8 to 1.4 | 98 to 79 | 200 to 83 |
| Zoom over Erbil, flat, Liberty | 1.13 to 1.01 | 1.5 to 1.5 | 78 to 35 | 129 to 43 |
| Paris, moved, Liberty | 1.12 to 0.95 | 3.1 to 1.0 | 67 to 54 | 133 to 59 |
| Globe, Liberty | 0.91 to 0.66 | 1.0 to 0.8 | 25 to 20 | 55 to 31 |

- Liberty is the same style on both sides, so its rows are the cost of the
  code. The built in rows hold the new look too.
- The raster thread is the same within 7%, both ways, which is within the
  spread between runs.
- Time in garbage collections during the move fell by 24 to 72%.
- A map at rest draws no frame, before and after.
- Over a map not loaded yet, moves cost the UI thread the same within the
  spread. The tile workers do up to 1.8 times the work, for the coarse tiles
  below.

The machine's speed drifts by a tenth or more between runs, so the two sides
took turns and only runs side by side are compared.

## What changed

- **A run of labels is one draw.** A label's halo and its ink were two draws,
  for each style layer. Glyphs with a halo are now in the stream twice, halos
  first, and the shader reads from the glyph which it is, so layers follow
  each other in one draw until their uniform block is full. Up to a quarter
  more bytes are written where every label has a halo.
- **The squares that clip tiles share one uniform block.** Each square is six
  vertices of its own instead of a matrix of its own.
- **About 100 fewer closure contexts a frame** (219 to 119 in Erbil), from
  functions that made one before finding they had nothing to do.

test/label_draws_gpu_test.dart holds the number of label draws, and that a halo
still covers the layer below and not its own.

## Why collections matter

Most of a short collection, 70 to 85% in samples, frees the native objects
behind the passes and command buffers of past frames: each recorded draw holds
copies of the metadata of its uniforms and textures until then. Flutter GPU has
no way to free a pass sooner. So the way to shorter collections is fewer draws
and fewer binds, more than fewer Dart objects.

## Memory

| View | Process, MB | Tile buffers on the GPU, MB |
| --- | --- | --- |
| Erbil, Liberty | 589 to 596 | 20 to 21 |
| New York, Liberty | 638 to 667 | 36 to 49 |
| Zoom over Erbil, Liberty | 732 to 754 | 68 to 89 |
| Paris, Liberty | 775 to 798 | 84 to 101 |
| Globe, Liberty | 790 to 830 | 88 to 105 |
| Globe, built in | 1,338 to 797 | 92 to 101 |

The views follow each other in one app, so each holds the tiles kept from those
before. Textures are 3 MB smaller, and on the built in globe 118 MB smaller.
The process holds the software driver's textures and buffers too, so a phone's
number is another.

In New York the growth is three coarse tiles, 14 MB, asked for first when a
moving map would show bare ground. They stay as they do that job, they count
against the limit on tile memory, and they go when the system asks for memory.

## Tried and left out

- **One bind group for what all flat layers share** (`BindingSet`): 170 fewer
  allocations a frame of 1,560, no gain in time that could be measured, and it
  needs Flutter 3.50.
- **Writing a frame's uniforms to the GPU buffer together:** 1 to 4% of the UI
  thread, within the spread. Every command buffer must then be sent after a
  flush, and a missed one draws garbage.

## Open

- After jumping from New York, the flat view of Erbil settles about 0.1 s later
  than in round 2 (0.61 to 0.72 s built in, 0.70 to 0.82 s Liberty). Opened
  first, or after another view of Erbil, it does not. The cause was not found;
  the coarse tile now asked for first is the likely one.
- The slowest frames, the GPU's time, power and real memory need a phone and a
  Mac: this driver does not tell how Vulkan or Metal record and submit.
