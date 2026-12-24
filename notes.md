# The default look

Branch `overhaul/2a-look`, at 8b1bfca. It has `overhaul/round-2` (948a9c1,
with the labels) and `overhaul/2b-web-start` (32dfda7) merged in. Suite and
pictures are of 6be489d; the library code is the same since. Every picture is vmap at 1280
by 800 points, the same view before (main) and after, with the built in styles
unless its title says otherwise. "Measured" is on a software GPU: counts and
memory carry over to a device, times do not.

| Picture | Shows |
| --- | --- |
| [low-houses.jpg](low-houses.jpg) | Erbil and Bruges |
| [new-york.jpg](new-york.jpg) | New York by day |
| [night.jpg](night.jpg) | New York and Paris at night |
| [hills.jpg](hills.jpg) | Zermatt, without and with the hills setting |
| [flat.jpg](flat.jpg) | Paris and Erbil from above, and Paris tilted |
| [globe.jpg](globe.jpg) | The globe, light and dark |
| [terrain-corner.jpg](terrain-corner.jpg) | The black corner in a terrain view, gone. Liberty with height tiles and hill shading |

## What changed

- Buildings and their shadows rise between zoom 14.2 and 15.2 and between 12
  and 35 degrees of pitch. A flat map stays flat.
- Night has fewer and less regular lit windows, softer roads and greyer
  buildings.
- Street names of the built in styles hide behind buildings.
- `VmapStyle.builtIn(hills: VmapHills())` shades and raises the ground. The app
  can name its own source of heights. Without it the style asks no server it did
  not ask before.
- `VmapRenderOptions(effects:)` is `auto`, `full` or `reduced`. Reduced casts no
  shadows. Auto starts full and changes to reduced on a slow GPU.
- Styles that an app brings keep the shaders they had.

## Memory and work, measured

| Tiles on the GPU, MB | Experiment | Now |
| --- | --- | --- |
| New York, pitch 68 | 125 | 64.6 |
| New York, pitch 72 | not measured | 56.1 |
| Erbil from above, zoom 14 | 60 | 11.3 |
| Low houses, Erbil | not measured | 7.1 |

- The shadow map is 38 MB of textures while a city is tilted, and nothing on a
  flat map. In Chrome at 1280 by 800, ratio 1: 66.5 MB of textures with
  shadows, 28.8 with `reduced`.
- A still map does not draw the shadow map again.
- Hills, 1280 by 800 at ratio 2. Tilted Alps: 36 more tiles, 4.8 MB to download,
  about 170 to 220 MB more process memory. From above: 17 tiles, 2.3 MB, about
  40 MB.
- New York draws 60 to 68 more frames after the camera stops, 147 to 166 before
  the last commit. The labels ask in turns which names stand behind a building.
  The rest of it is how those turns are paced, which was not changed here.

The Alps, Chrome and shadow map numbers are from c374cad, before the last merges.

## Checks

- MapLibre 6.23.1 render suite with `--gpu`, clean build: 1,418 of 1,778 in
  scope, 1,424 of 1,873 in all. The floor is 1,410. Before the labels came in it
  gave the same. `symbol-z-order/pitched` turned green and `icon-overlap/always`
  red. That test is
  also red on main when it runs alone, and green in earlier whole runs of this branch, so it
  depends on what runs before it. The cause was not traced.
- `flutter test`: one failure, "clearing the cache goes past a folder it cannot
  delete", which fails on main too. The likely cause is that the container runs
  as root.
- The 34 unit tests that need a GPU pass.
- Rounding: 4e-6 taken off inside every unpacking floor changed only which
  labels were chosen, in five views, at c374cad.
- Chrome, four views at c374cad: they look right.

## Known limits

- Buildings on raised ground cast no shadow.
- A building cut by a tile edge can change its window pattern there.
- A place the data marks as one building becomes one block, as the citadel in
  Erbil does.

## Not checked

A phone, or any real GPU: speed, heat and rounding on it.
