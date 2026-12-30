# The globe's tile memory

Why the globe held 83 MB of tiles where MapLibre holds 14, and what was done.
It goes on from [globe-tiles.md](globe-tiles.md). The state before is 2aee95f.

Measured means here: Chrome 159 by `tool/versus.sh`'s page with a software GPU,
1280x800 at 2 pixels a point, against MapLibre GL JS 6.23.1 over the same tiles.
Buffer sizes are those asked for. Times are the maps' own work on that machine.
Nothing here was run on a phone.

## Result

GPU buffers in MB, at rest and after a move:

| | Before | Now | MapLibre |
| --- | --- | --- | --- |
| Liberty over the Alps, globe with hills, zoom 10.5 | 68, 82 | 16, 18 | 12, 15 |
| The same half way to the flat map, zoom 11.5 | 58, 67 | 10, 10 | 10, 10 |
| The globe without hills, zoom 10.5 | 52, 68 to 75 | 12, 14 | 10, 13 |
| Built in style, globe, zoom 4.8 | 12, 12 | 10, 11 | 5, 5 |
| Flat Alps with hills | 26, 26 | 19, 19 | 9, 9 |
| Flat New York | 44 to 47, 48 to 49 | 35, 39 | 16, 16 |
| Flat Paris | 50, 57 to 68 | 49, 66 | 52, 59 |
| Flat Zermatt | 15, 19 | 12, 15 | 6, 7 to 8 |

- First full picture, ms, before and now, medians of 3 taken in turns, twice:
  globe with hills 2,190 and 2,487 to 1,533 and 1,608; half way 2,238 and 2,435
  to 1,378 and 1,398. MapLibre took about 1,000 to 1,150.
- Own work a moving frame, ms, the same runs: globe with hills 2.8 and 3.3 to
  2.8 and 3.1; half way 3.2 and 3.2 to 3.4 and 3.6.
- Draws a moving frame: globe with hills 60 to 28, without 186 to 108, half way
  63 to 28. Flat views within the spread, but for Paris, 130 to 116.
- Pictures: without hills the same (one pixel off by more than 24 of 255). With
  hills 3,174 of a million pixels differ, thin lines on far slopes; every name is
  where it was.
- MapLibre's render suite: 1,536 of what must pass, as before. The floor is 1,529.

## What it was

- **Tiles beside the view.** This was most of it. Whether a tile was in view was
  judged by the bounds of its corners on the screen. On a turned and tilted map
  those bounds are far larger than the tile, and corners behind the camera made
  them meaningless. The Alps took 32 tiles where the flat map takes 13. Now a
  tile is out when all of it lies past one side of the view, or when a line along
  one of its edges parts it from the screen. 3,000 random views took 62,903 tiles
  before and take 25,691 now; a grid of 3,600 points a view finds 23,610 of them
  in use.
- **16 bytes for every vertex.** A fill needs 8 of them, a plain line 12. A tile's
  stream now holds vertices of three sizes, one after another. A layer is
  written larger than it has to be where that saves a draw worth more
  (`GpuStream.drawBytes`, 32 KB).
- **Round line ends of nine vertices.** They are two now, and the pixel shader
  cuts the half circle, as MapLibre's does.

## Faults found on the way

- One random view in 60 lacked a tile that was in view: a coarse tile none of
  whose sampled points was on the screen was left out with all below it. None of
  the 3,000 does now. `test/globe_test.dart` holds both this and the count.
- That had left out the farthest ground of a globe turning into the flat map.
  Now that it is drawn it needs its fog, which stopped at the edge of the whole
  globe (`fog.frag`).

## What it costs

- **More GPU pipelines on phones and desktops.** Drawn ahead at rest for the
  scenes of `tool/vulkan.sh first`: 75 in place of 57. No movement waits for one
  there. How long a phone takes to compile them only a phone can tell. In a
  browser the sizes share a program.
- **A line with an offset** takes the whole vertex and the larger shader, where it
  had the small shader before. A tile based GPU keeps more for it. No style
  measured here has one.
- **Tiles just past the edge** of a globe are no longer loaded by chance, so a
  drag meets them as it does on the flat map: when they come into view or the
  movement is about to bring them.

## What is left

- MapLibre's rule for coarser far tiles stays out: valleys would lose names.
- Buildings take 20 bytes a vertex and are 32 to 37 MB of flat Paris.
- The built in style's globe at zoom 4.8 still takes twice MapLibre's.

Not run: a phone, a real GPU, Firefox and WebKit (their drivers are not on the
machine used). `tool/browsers.sh` passed its scenes in Chrome.
