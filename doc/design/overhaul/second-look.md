# A second look at the look, the renderer and the API

Measured on 2026-12-26 on Linux with a software GPU: counts and memory
compare, times say nothing about a phone. Pictures and memory are at 430 by 860
points, ratio 2, the size of a phone. [M] was measured, [R] read in the source
or the tiles, [J] judged. The findings are ranked by what they give an app or
its users.

## Changed

1. **The built in look had no order.** Paris was written as large as the towns
   around it and countries like cities; clinics and offices were the first
   places named, as the tiles rank them first [R]; seas, rivers and airports
   had no names; a road tunnel under a river looked like a bridge [M, pictures].
   Now a city's name grows with its rank, countries are spaced and grey,
   stations, parks and sights come before shops, names take a colour by kind,
   and tunnels are see-through. Offices, clinics and bus stops are left
   out until close up. Tunnels of service roads and tracks are not drawn.
2. **The globe held 34 to 67 MB for one flat colour.** The atlas that lays the
   ground on the globe was full size even with nothing but colours in it. It is
   now small until a line, a pattern or a picture needs it.
3. **Names hung over the edge of the globe into the sky.** A place seen at a
   very low angle is not named. Styles given by URL or JSON keep MapLibre's
   rule.
4. **`featuresIn` could not be told which layers to ask,** as `featuresAt` can.
   It takes `layers`, and does not read sources those layers do not use.
5. **The credit was a white box on a dark map.** It is dark there now, and
   `VmapCredit` in `package:vmap/host.dart` gives it to other map widgets.
6. **`VmapStyleEdit.applyAll`, `same` and `styleValue` are the engine's own.**
   They are marked internal.

What it costs and saves [M]:

| | Globe | Europe | Paris | New York |
| --- | --- | --- | --- | --- |
| Zoom | 1.6 | 4.6 | 14 | 11 |
| Textures made while loading, MB | 96.9 to 63.4 | 96.9 to 63.4 | 21.9, same | 21.9, same |
| Tiles at rest, MB | 4.4, same | 10.7, same | 18.1 to 17.9 | 11.4, same |
| Draws a moving frame | 14 to 16 | 16 to 18 | 57 to 59 | 54 to 57 |
| Uniform binds a moving frame | 21 to 27 | 40 to 46 | 89 to 95 | 77 to 87 |
| Paint of a moving frame, ms | 0.79, 0.78 | 1.40, 1.38 | 0.86, 0.85 | 0.81, 0.84 |

Germany at zoom 6.3 made 130.5 MB of textures and makes 63.4 MB. The render
suite passes 1,439 of 1,778, the same number as before.

## Tried and taken out

- An edge on flat buildings: it doubled the tiles in memory, 18.1 to 36.4 MB
  in Paris [M], as an edge of another colour becomes wide lines [R].
- Dashes for tunnels: they moved along the road where a tile was replaced, which
  `tool/steady.sh` caught in the turn at night [M].
- Ferry lines: too many of them around harbours [J, pictures].

## Worth doing, not done

1. Names in the language of the app. The built in look writes the local name,
   so a reader of one script cannot read most of the globe; `languages` changes
   it. A default taken from the app's locale would change every map at once.
2. Edges of fills as thin lines that share the fill's corners, which would make
   building edges cheap. It touches the drape, the multisampled pass and a
   shader.
3. Shields for road numbers and icons for places. The built in look has no
   sprite, as it makes no request the tiles do not need; both would have to be
   drawn by the package.
4. `VmapStyle.copyWith` cannot take hills or languages away, only replace them.
5. `Vmap.engine` ignores the settings the engine already has, without a word.
6. The credit is not a link.

## Not checked

A real phone, Safari and Firefox. Whether the colours of names read well in
sunlight, and how the small atlas behaves on a phone's GPU when a pattern or a
line comes into view.
