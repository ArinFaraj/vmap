# The default look, an experiment

Branch `overhaul/2a-look-experiment`, from `overhaul/round-2-plan`. It is a
quick build to judge the look by, not for merging. Every picture is vmap at
1280 by 800 points, ratio 2, the same view before and after, and the default
styles with no setup unless its title says so.

| Picture | Shows |
| --- | --- |
| [low-houses.jpg](low-houses.jpg) | Erbil and Bruges |
| [new-york.jpg](new-york.jpg) | New York by day |
| [night.jpg](night.jpg) | New York and Paris at night |
| [hills.jpg](hills.jpg) | Zermatt, without and with height tiles |
| [paris.jpg](paris.jpg) | Paris, tilted and flat |
| [globe.jpg](globe.jpg) | The globe, light and dark |
| [shadow-map.jpg](shadow-map.jpg) | The new look without and with the shadow map |
| [chrome.jpg](chrome.jpg) | New York in Chrome, software WebGL |

## What is in it

- Buildings in 3D, lit per pixel by sun, sky and light from the ground, with
  windows. They cast shadows on the ground and on each other, and the ground
  and walls darken where little sky is seen.
- Haze with distance on flat ground, and a sky.
- Warmer land, clearer roads.
- Night: lit windows, street light on the lower floors, glowing roads.
- The globe below zoom 5 to 6.5, with an even blue rim.

Only the built in styles carry the new look. A style from an app keeps the old
shaders.

## What the shadow map costs

Measured on a software GPU while the map moves. Counts and memory carry over to
a device, times do not.

| | Old look | New look, no shadow map | With it, 2048 |
| --- | --- | --- | --- |
| Draws, New York / Paris | 371 / 247 | 93 / 67 | 101 / 72 |
| Binds | 757 / 505 | 253 / 183 | 265 / 188 |
| KB written a frame | 249 / 227 | 231 / 197 | 264 / 196 |
| Dart paint, ms | 4.9 / 3.7 | 3.8 / 2.9 | 3.4 / 3.5 |
| Dart heap a frame, KB | 1491 / 1357 | 864 / 693 | not compared |
| Tiles on the GPU, MB | 33.4 / 5.0 | 83.7 / 19.4 | the same tiles |
| Whole software frame, ms | 406 / 233 | 807 / 505 | 976 / 615 |

- The shadow map adds 38 MB of textures. About 17 MB of that is a depth buffer
  that a phone may keep in tile memory (judged, not measured).
- A still map draws nothing more for it. It is made again only when the camera
  reaches a new area or a tile arrives, at most every 250 ms: about three times
  on the New York path.
- It makes the whole software frame about 21% slower than the new look without
  it. A real GPU has to say what that is on a phone.
- A size of 4096 would take four times the memory, about 150 MB (arithmetic, not
  measured).
- The old look has no 3D buildings, which is why the new one holds more tile
  data.

## Checks

- MapLibre 6.23.1 render suite with `--gpu`: 1,418 of 1,778 in scope, 1,424 of
  1,873 in all. The floor is 1,410. The code this branch started from scores
  1,422 in all on the same machine. No test fails only here. After the globe rim
  changed, the 48 sky and atmosphere tests were run again, with the same result
  for each.
- Liberty, eight pictures before against after: identical without labels, at
  most 0.002% of pixels differ with them. Its globe was not compared.
- `flutter test`: 495 pass, 2 fail.
  - "the built in light and dark styles build tiles the same way" fails because
    of this experiment: night has its own road glow and building colours, so a
    switch between light and dark builds the tiles again. The full build has to
    solve this.
  - "clearing the cache goes past a folder it cannot delete" also fails without
    this change. The likely cause is that the container runs as root.
- Chrome draws it. A crash showed up on the web and is fixed on the branch: a
  `projection` type given as an expression ended in an illegal cast. The same
  code is on main (read, not run there).

## Tests that stay red while app styles keep today's look

All of these fail today as well. The effects exist now, but only for the built in
styles.

- Fog and sky on flat ground, 14: `sky/fog-without-terrain`,
  `sky/fog-without-terrain-fill-extrusion`,
  `sky/fog-without-terrain-layer-order`, `sky/fog-without-terrain-roll`,
  `sky/horizon-high-zoom`, and `default`, `function` and `global-state` of
  `sky/horizon-color`, `sky/sky-color` and `sky/sky-horizon-blend`.
- Globe rim, 3: `projection/globe/atmosphere/atmosphere-blend/interpolate-to-1`,
  `projection/globe/atmosphere/pitched`,
  `projection/globe/terrain/atmosphere/atmosphere-blend/interpolate-to-1`.
  Measured: these three pass when MapLibre's thinner rim is used for every style.
- Wall occlusion, 4: `literal`, `opacity`, `pattern` and `terrain` of
  `fill-extrusion-ambient-occlusion-wall`.
- Ambient light, 2: `light/ambient-color/literal` and
  `light/ambient-color/pattern`.

The causes of the last two groups and of the fog group are read from the code,
not measured. The fog tests on the globe and on terrain may belong here too.
That was not checked.

## Known limits

- Hills need height tiles, and the default styles load none.
- Buildings on raised ground cast no shadow on it.
- Street names still run across towers.
- A place the data marks as one building becomes one block. The citadel in Erbil
  does, and hides its streets.
- A building cut by a tile edge can change its window pattern there.
- Some night walls show a few dark specks in Chrome.

## Not checked

A phone, Vulkan, Metal or any real GPU: speed, heat, and rounding in the new
shaders. The rounding test for unpacked numbers was not run on them. The unit
tests that need a GPU were not run.
