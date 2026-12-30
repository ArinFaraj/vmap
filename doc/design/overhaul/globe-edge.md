# The edge of a globe that is partly flat

The built in styles turn from a globe at zoom 5 to a flat map at zoom 6.5. On a
tilted map in between, the ground ran far past the glow of the globe's edge and
ended ragged against the stars, and what lies behind the map showed between
ground and sky. Ground, names, air, sky, tiles and touches now share one edge at
every step.

Measured means here: Linux with a software GPU, and Chrome on it. Nothing here
was run on a phone.

## The cause

The shaders lay each point between its place on the globe and its place on the
flat map. All else asked the whole globe: the plane that cuts off its far side,
the choice of tiles, which names face the camera, the glow and the sky. Half
way, the ground's own edge is much farther off and higher on the screen.
MapLibre works the same way. Its globe turns flat at zoom 11 to 12, where so
little of the globe is in view that it hardly shows.

## The edge

- `Globe.ground` gives a point of the ground as it is drawn, on the scale of the
  unit sphere, for any share of globe.
- `GlobeHorizon` walks from under the camera outward in 32 directions to where
  the ground ends: where it hides what is behind it, where it sinks past the
  ball that bends as it does at the map's middle, or where the flat map ends.
  The middle one is needed as mercator stretches toward the poles: half way,
  ground to the north can rise again behind its own edge.
- The 32 angles go to the shaders of the air and the sky, and a plane fitted
  through them to all that asks what is on the near side.
- `as_on_globe` turns a line of sight into the one that is as far past a whole
  globe's edge, so MapLibre's formulas for air and sky stay as they are.
- The sky is laid over the ground and under the names, and cuts the ground at
  the edge to the pixel. Without hills it carries the flat map's haze, which
  comes in as the globe goes. With hills it also goes, by depth, wherever there
  is no ground. A summit past the edge, which would stand two or three pixels
  over it, is hidden with the ground there: in a wide view to the north that
  ground rises again, and it showed past the glow in the first version of this.
- The sky and the glow are drawn only in the rows of the screen where they show.
  Close by, the globe no longer has a thin blue over all of its ground.
- Tiles are the copy of the world nearest the map's middle. Before, half the
  ground past the date line was missing on a map that was partly flat.

Only styles with a look of their own, the built in ones, have this edge. Other
styles are drawn as MapLibre draws them, and its render tests hold them to that.

On the web a second fault is mended: with hills, the page laid the ground's
colour under the whole map while it was partly a globe, and the sky, which is
half see-through there, came out gray. `Globe.fillsView` tells when the ground
fills the screen.

## Cost

Moving map, 900 by 700 at one pixel a point, night, before and now:

| View | Draws | Triangle corners | Tiles |
| --- | --- | --- | --- |
| zoom 5.5, tilt 60 | 83 / 69 | 4.52 / 3.79 million | 31 / 22 |
| zoom 6, tilt 60 | 111 / 87 | 5.31 / 4.30 million | 35 / 30 |
| zoom 5.6, tilt 60, hills | 29 / 21 | 0.61 / 0.45 million | 37 / 29 |

Work of a frame at rest on all processor threads, software GPU, with hills at
zoom 5.6, before and now, two rounds each in turn: tilt 35, 139 and 141 ms
against 124 and 138; tilt 60, 254 and 228 against 257 and 254, where far ground
and names that were cut off now show. The walk takes 0.1 to 0.2 ms a frame of
Dart time, uncompiled, and only between globe and flat map. What the sky costs the
GPU of a phone was not measured: it is one more layer over the whole screen
there, cheap where all is ground.

## Checks

- `test/globe_horizon_test.dart`: the drawn ground ends at the edge of its air,
  the edge moves without a jump from globe to flat map, and a finger finds each
  place up to the edge.
- `test/globe_edge_gpu_test.dart`: nothing behind the map shows, the brightest
  line of the glow is at the edge, and with hills the sky past the edge is the
  one without. It fails on the version before.
- MapLibre's render suite: 1,537 in scope pass, 1,536 before.
- `tool/browsers.sh`: scenes `globe-edge`, `globe-edge-day`, `globe-edge-hills`.
- Pictures from zoom 4.9 to 6.55 at tilts of 55 to 75, by night and by day,
  with and without hills, wide and at a phone's size, to the north, east and
  south, at 70 degrees north and over the date line.

## The sky over the flat map

The haze of the built in styles was laid whole over all that is above the
horizon, so past 60 degrees the sky was one plain colour. Now it thins out going
up, by `exp(-3 h)`, where h is the height over the horizon as a share of the
horizon's height over the middle. `light.frag` has it for the flat map and
`globe_sky.frag` for the end of the globe, from the same line, so nothing jumps
at zoom 6.5: a test holds the two within 12 levels of 255 of each other. With
hills the sky was not covered before either, and stays as it was.
