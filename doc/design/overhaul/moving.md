# Routes and moving things

Measured on 2026-12-26 on Linux and in Chrome, both on a software GPU: counts,
bytes and Dart time compare, frame times say nothing about a phone. [M] was
measured, [R] read in the source, [J] judged.

`package:vmap/moving.dart` has two layers for `customLayers`:

- `VmapRoute`: a line with a border, parts in colours of their own, what is
  passed in another colour or gone, and what buildings hide showing faintly.
- `VmapFleet`: thousands of things, each with a place, heading, size, picture,
  colour and opacity, that glide to where they were last told to be.

Both are custom layers inside, drawn in the map's pass with its depth. They
touch neither tiles nor style, and the map's own shaders are as they were.

## What they cost

A moving frame of the fixed views, native, with a route of 401 points and
things of which a sixtieth hear of a new place in every frame [M]:

| View | Draws: map, 1,000, 10,000 | KB written | Paint, ms |
| --- | --- | --- | --- |
| paris-tilted | 95, 100, 100 | 27, 31, 137 | 1.1, 1.3, 1.7 |
| new-york | 156, 161, 188 | 36, 40, 153 | 1.4, 1.5, 1.8 |
| zermatt, raised | 44, 59, 59 | 14, 21, 140 | 1.1, 1.5, 2.2 |
| globe | 22, 25, 25 | 5, 9, 115 | 0.6, 0.8, 1.0 |

New York draws 156 or 182 between runs without the layers too, by which tiles
the move had loaded.

- **Progress.** A frame in which only the progress changes writes the route's
  one uniform block of 288 bytes [M], one for each copy of the world in view.
  No point and no tile is sent again [R].
- **Moving things.** No tile is built again. A thing on its way costs nothing
  on flat ground until it is told again: the shader works out where it is. Told
  again it is 48 bytes, once for each of four buffers [R].
- **A map without them** draws, binds and writes as before, and its pictures are
  the same on four fixed views [M].
- **Out of view.** Things and progress that glide where the view does not show
  them ask for no frames, but on the globe and over raised ground.
- **Dart.** A path of 100,000 points takes 40 to 100 ms to set, unoptimized;
  10,000 calls of `move` take 5 ms, unoptimized [M]. Set very long paths once,
  not each frame.
- MapLibre's render tests pass as before, 1,439 of 1,778 in scope [M].

In Chrome both draw on tilted and raised ground and on the globe [M]. There
the changes to a fleet are gathered into few writes, so 10,000 things that
change here and there send about 470 KB a frame [M], since a write is a call
to the browser, which costs more than the bytes [J].

## How they are drawn

- **Places** are a cell of 1/2048 of the world and a share of it, both floats,
  and the shader subtracts the camera's cell first. They are exact to about
  2 mm at any zoom.
- **The route** is one instance a segment. The same buffer of points is bound
  four times, each a point further on, so a segment knows its neighbours. The
  fragment shader measures the distance to the segment, which gives round
  joins, ends and smooth edges without multisampling. Where the route is see
  through, neighbours share a corner along the line that halves it, so it is
  not drawn twice.
- **Long routes** are thinned to a quarter of a pixel at every second zoom, and
  runs of 128 segments out of view are left out.
- **Behind buildings** is a second pass over the same instances with the depth
  test turned round. A fleet has it off by default: a thousand things seen
  through towers are clutter [J].
- **Raised ground** wears the route in its texture with the style's flat layers,
  and the texture is drawn again only when the progress moves by a pixel of it.
  Things are lifted by the heights at their places, looked up again when a
  thing moved half a pixel on or heights loaded. Before that rule, 10,000
  things took 3.0 ms of a frame in place of 1.2 [M].

## Limits

- The canvas renderer draws neither.
- Over raised ground a route does not show through buildings.
- A route under a named style layer is under the buildings and does not show
  through them.
- A see-through route that crosses itself is darker there.
- One pixel in some hundreds on a corner of a see-through route may be drawn
  twice [M].
- A fleet has at most 64 pictures, and its things are not sorted by depth: the
  later added is drawn over the earlier.
- A long glide goes straight on the Mercator map, not along a great circle.

## Not checked

- A real device: frame times, the packed numbers and the edges, which use
  derivatives, on phone GPUs.
- Safari and Firefox.
- OpenGL ES devices.

`tool/fixed_views.sh --moving` measures both over the fixed views, with
`THINGS` things. `bench/lib/moving_web.dart` is a page with them.
