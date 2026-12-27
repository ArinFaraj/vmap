# Memory on the GPU

What a map holds on the GPU, by kind, what was let go, and what is left. The
state before is 92962fb.

Measured with a view of 2560x1600 pixels: in Chrome by counting what WebGL is
asked for (`tool/versus/count_gl.js`), natively on Linux by counting what
Flutter GPU is asked for (`tool/fixed_views.sh`), with a software driver. These
are the sizes asked for. What a driver adds or saves is not in them, and no
phone was measured.

## Result

Built in style, MB, before and now:

| | Textures | Tile buffers at rest | Tile buffers after a move |
| --- | --- | --- | --- |
| New York, tilted, Chrome | 109 to 79 | 56 to 46 | 80 to 60 |
| Erbil, tilted, Chrome | 109 to 79 | | |
| New York, tilted, Linux | | 64 to 52 | 95 to 73 |

Liberty:

| | Textures | Tile buffers at rest | Tile buffers after a move |
| --- | --- | --- | --- |
| New York, tilted, Chrome | 69, the same | 58 to 52 | 74 to 64 |
| Paris, flat, Chrome | 69, the same | 56 to 52 | 81 to 69 |
| Zermatt, hills, Chrome | 156 to 143 | | |
| New York, tilted, Linux | | 64 to 60 | 85 to 81 |
| Paris, flat, Linux | | 61, the same | 121 to 88 |

- What tiles are in memory after a move depends on when each came, so the last
  column varies by up to a tenth from run to run.
- On a desktop a map that was tilted and is flat again holds 131 MB less.
- Pictures of eight views in Chrome are the same but for the shade of single
  pixels of walls, 0.125% of them in New York and fewer elsewhere. The render
  suite passes 1,439 of 1,778 as before.
- In Chrome the processor time of a moving frame is within the spread between
  runs of the old build.

## What was let go

- **The light map of the buildings, 38 to 8 MB.** The heights of buildings seen
  from the sun and from above were two channels of one map of 2048x2048, and its
  depth was kept beside it. They are two maps of half the size, drawn one after
  the other with one depth. The second map is needed only while the light is
  softened, and goes 2 seconds after the last tile with buildings came. So does
  the depth on the web.
- **The ground's texture on hills, by a page for every 4 tiles.** The texture
  that flat layers are drawn into grew by doubling, with a stencil as large.
  It is pages of 4096x1024 now, which share one stencil and go when empty.
  Built in styles hold the ground to three texels a screen pixel at most.
  An app's style keeps the ground as sharp as it was: the same limit made its
  roads softer, twice as far from MapLibre's picture.
- **Four samples a pixel, 131 MB, on desktops.** Tilted maps, hills and globes
  are drawn with four samples, flat maps with one. The samples stayed for good
  once made. A desktop lets them go 3 seconds after the last frame that needed
  them. On phones and Apple silicon they are asked for as memory that lives
  within a pass alone, so nothing is let go there.
- **A road and its casing are held once.** Each layer had a copy of its
  geometry, as a vertex names the slot its paint is in. Now a second layer over
  the same shapes is a second draw of the same indices, with a slot table that
  has its own paint in the same places. Layers whose filters differ in words
  and pick the same features count as the same. It costs up to two draws a
  tile, so it is done from 128 KB on; less is copied as before. In dense cities
  it also brings many tiles under 65,536 vertices, where an index takes two
  bytes and not four.

## What the last one costs

Two native builds that differ in nothing else, a copy each and one held twice,
taking turns, three runs each of 480 frames, the middle one:

| View and style | UI thread, ms a frame | Tile buffers with their slack, MB | Process, MB |
| --- | --- | --- | --- |
| New York, tilted, built in | 0.94 to 0.94 | 25 to 29 | 648 to 641 |
| Paris, moved, built in | 0.92 to 0.88 | 81 to 81 | 776 to 761 |
| Paris, flat, built in | 0.95 to 0.96 | 134 to 113 | 740 to 697 |
| New York, tilted, Liberty | 1.02 to 1.05 | 29 to 29 | 619 to 615 |
| Paris, moved, Liberty | 0.91 to 0.98 | 65 to 73 | 722 to 718 |
| Paris, flat, Liberty | 1.06 to 1.11 | 168 to 156 | 834 to 805 |

- The built in style's frames cost the same. Liberty's middle runs are 0.03 to
  0.07 ms longer, most of it within the spread of the runs (up to 0.09 ms).
- Collections of short lived objects took up to 1.4 times as long over the
  whole move in the built in style, as there are more draws to free.
- Native apps take buffers for tiles in blocks of 4 MB, and two rows needed one
  or two blocks more for fewer bytes. Tiles that were too big for a block and
  had buffers of their own size now share blocks, which is the likely cause,
  not traced.

## A fault found on the way

In a browser the ground of two tiles showed another tile's picture for one
frame, once in 28 plays of a dive into New York. A pass is recorded and issued
when the next begins, and letting go of targets in between deleted every
framebuffer, the one it was to draw into among them. The light map is let go in
mid frame 60 frames after the last building, which came right after the ground
was drawn. The code is older than this work. Made to happen in every frame, it
changed 30% of the picture, and none that can be seen with the pass issued
first, as it is now. No test holds it: those that draw run natively.

## What is left

- **Two canvases on the web, 66 MB of the 69.** One is the map's, as large as
  MapLibre's. The other is Flutter's own, which every Flutter page has.
- **Coarse tiles in New York, 14 MB.** They are asked for first, so a fast move
  never shows bare ground. Kept on purpose.
- **Outlines of buildings in Liberty.** A fill with an outline of another colour
  has it as lines with triangles of their own, 2 MB in each tile of Manhattan
  at zoom 13, which a tilted map holds in the distance and never shows there.
  They could be drawn through the fill's vertices, as outlines of the fill's
  own colour are. About 10 MB, judged.
- **Four byte indices in the largest tiles.** Drawing them in pieces would halve
  them, for more draws. About 5 MB in New York, judged.
- **33 MB while New York moves on the web.** The picture that arriving tiles fade
  from, and its depth. Gone a second after.
- **16 MB in some page loads.** Until Flutter's canvas has caught up with the
  page, frames go through it, and it sometimes keeps the last one. Showing
  nothing until then would avoid it, and the map would come later.

## Needs a device

- Whether phones really allocate nothing for samples and depth that live within
  a pass.
- What making the samples or the light map again costs in the first frame after
  a rest.
- The memory of the whole process, and frame times.
