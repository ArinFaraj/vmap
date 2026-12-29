# Road signs, place icons and edges in the built in look

Measured on 2026-12-26 on Linux with a software GPU, at 430 by 860 points,
ratio 2: counts and memory compare, times say nothing about a phone. [M] was
measured, [R] read in the source, [J] judged from pictures of 21 views by day
and by night, on flat, tilted and globe maps.

## What it draws

- **Road signs.** The numbers of motorways from zoom 7, of trunk roads from 8
  and of primary roads from 11. By day motorways have a dark plate and the other
  roads a pale one with a dark rim; by night all have a dark one. They are placed
  after every name, so a sign only takes room no name wants.
- **Place icons.** 26 shapes, each a disc in the colour of its kind of
  place with the shape cut out of it. The name goes under the icon, or beside
  or over it where there is no room under it. A place with no room for its name
  shows its icon alone. A class without a shape shows its name, as before.
- **Edges of flat buildings.** One pixel, a little darker than the building by
  day and lighter by night, so the houses of a block can be told apart.

Signs and icons take their colours from the palette, so an app's own colours
reach them.

## Where the shapes come from

All of them were drawn for this package, as circles, boxes, lines and polygons
in `lib/src/style/sign_shapes.dart`. No icon set was copied or traced, so there
is no licence to note. The package draws them to one image of distances to
their edges when a map starts. The style names it as `vmap:signs`, which is
never fetched.

## Cost

Before and after, over a moving frame [M]:

| | Draws | Paint, ms | Label memory, KB |
| --- | --- | --- | --- |
| Erbil, zoom 11 | 24.6, 31.6 | 0.49, 0.51 | 42, 49 |
| Erbil, zoom 17 | 25.0, 27.0 | 0.49, 0.50 | 43, 53 |
| Paris, zoom 17, tilted | 50.7, 54.7 | 0.79, 0.82 | 171, 184 |
| New York, zoom 11 | 56.8, 59.4 | 0.59, 0.63 | 50, 55 |
| Tokyo, zoom 12 | 24.5, 28.3 | 0.71, 0.73 | 73, 99 |
| Cairo, zoom 15 | 35.7, 37.7 | 0.54, 0.54 | 47, 49 |

- Textures grow by 0.2 MB. Tiles take the same memory [M].
- An app grows by 21 KB compressed, 1,956 to 1,977 [M, `tool/app_size.sh`].
- The first full picture in Chrome is not measurably later: 1,540 and 1,674 ms
  against 1,575 and 1,682 before, in turns [M, `tool/web_load.sh`].
- The edges cost no draw and no memory: a fill has had a one pixel outline in
  its own colour all along, and this gives it another [R].

## What gave way

No name of a city, a street, an area or water was lost in the 21 views by day.
39 names of places went and 36 others came, 888 names before and 885 now. Most
of it is in two crowded views: Erbil at zoom 17 names 38 places and streets
instead of 41, and a tilted Paris 71 instead of 74 with 15 icons alone [M].

## In the engine

- Icons that are distances, and icons fitted to their text, stay on the GPU
  while the map moves, as plain icons did. Without it, a moving frame took 40 to
  70% longer to paint.
- An icon fitted to its text keeps its padding in proportion on a tilted map.
- A label with several sides to stand on could go between two of them for ever,
  so the map never came to rest: seen in tilted Paris. No unit test shows it; it
  was found and checked by settling that view six times.
- A fill layer may name the colour of its edge as `vmap:fill-edge-color` in its
  `metadata`.

## Limits

- The edges are not drawn where the map is multisampled: on the globe, over
  raised ground and among standing buildings.
- Signs have one plate for all countries. The tiles name the network of a road
  only in some of them.

## More signs that are easier to see, 2026-12-29

On a phone few signs were noticed. The same style drawn by MapLibre GL JS, at
the same places, showed more [M]. Three causes, all mended:

- A number kept 260 points from itself, the distance meant for street names.
  Signs now keep 160.
- A sign just off the screen could keep the next one on the screen away. Now
  signs on the screen are placed first.
- The plates had the colour of their road and were lost on it. They now stand
  out, and are slightly larger. Every number has a contrast of 4.5 or more.

Signs placed, those up to 100 points off the screen included, at 360 by 800
points [M]:

| | Before | After |
| --- | --- | --- |
| Frankfurt, zoom 11.5 | 14 | 18 |
| Frankfurt, zoom 10 | 14 | 19 |
| Frankfurt, zoom 11.5, tilted | 14 | 20 |
| New Jersey, zoom 12 | 11 | 15 |
| Erbil, zoom 11.5 | 12 | 17 |

The number of other names is the same in all of them. Central Paris has no signs
because the tiles hold no road numbers there [R].
