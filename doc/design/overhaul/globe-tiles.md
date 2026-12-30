# Tiles on the globe

What the tiles of a globe hold on the GPU, why it was so much, and what was
let go. The state before is 069dd56.

Measured means here: Linux, a software GPU, 1280x800 at 2 pixels a point, and
Chrome by `tool/versus.sh`. These are the sizes asked for. Nothing here was run
on a phone.

Most of what is named as left here is gone since: [globe-memory.md](globe-memory.md).

## Result

Tile buffers on Linux, MB, before and now:

| | Still map | At the end of a move |
| --- | --- | --- |
| Liberty over the Alps with hills, zoom 10.5, pitch 60 | 124 to 67 | 294 to 149 |
| The same without hills | 95 to 51 | 275 to 139 |
| Built in style, zoom 4.8, pitch 50 | 34 to 22 | 50 to 32 |
| Liberty, the whole globe, zoom 1.6 | 4.4 to 2.1 | |
| Liberty with the globe, Paris, zoom 13.2 | 34 to 23 | |

In Chrome, before, now and MapLibre GL JS 6.23.1:

| | Globe with hills, zoom 10.5 | Half way, zoom 11.5 | Globe, no hills |
| --- | --- | --- | --- |
| GPU buffers, MB | 151, 83, 14 | 123, 67, 10 | 138, 68, 13 |
| First full picture, ms, before / MapLibre then | 3,028 / 1,531 | 3,083 / 1,629 | 2,479 / 1,367 |
| First full picture, ms, now / MapLibre now | 2,849 / 1,368 | 2,766 / 1,512 | 2,308 / 1,142 |

- The pictures are the same: none of the pixels over the Alps without hills is
  off by more than 24 of 255, and the hills differ as two runs of one build do.
- The first picture gained nothing that can be told from the pace of the
  machine, which was faster for MapLibre too.

## What it was

- **Every triangle had corners of its own.** On the globe fills are cut along a
  grid, so that they bend. The cutter wrote three new vertices for each
  triangle, cut or not, where the flat map has one for every triangle around a
  corner. Each corner is written once now, by its place in eighths of a tile
  unit, which is what the GPU gets. A layer over the same shapes as an earlier
  one draws those again, as on the flat map.
- **Indices of four bytes.** Most tiles from zoom 4 to 9 have more than 65,535
  vertices there. The indices are in pages now, each counting from a vertex of
  its own in two bytes. It costs such a tile a draw or two more (298 to 322 in
  the heaviest view), on the flat map as well. A tile whose triangles jump
  about too much for that keeps four bytes.

## What was left as it is

- **Far tiles are finer than MapLibre's.** On the globe a tile's zoom follows
  its distance alone. MapLibre, and vmap on flat ground with hills or past 60
  degrees, take coarser ones where the ground is seen at a slant. Tried with
  that rule, with all of the above: 71 MB in place of 83 with hills in Chrome
  and 74 in place of 68 without, so nothing sure; a moving frame 3.1 ms in place
  of 4.1; the first picture 1.8 times MapLibre's in place of 2.1. But valleys
  lose about half of their names, and the ground of hills gets softer to the
  sides, which can be seen. So it is out.
- **A vertex takes 16 bytes,** a fill's too, where MapLibre's fill takes 4: one
  stream holds all kinds, which is why a tile is one draw and not twenty.
- **Buildings cut for the globe** still have corners of their own. They come from
  zoom 14, where only a style with the globe up to zoom 12 has them. 1 or 2 MB in
  New York (judged).
- **Tiles out of view** stay up to 192 MB on a desktop and 96 on a phone
  ([gpu-memory.md](gpu-memory.md)). The end of a move has about twice the tiles
  that a still map has.
