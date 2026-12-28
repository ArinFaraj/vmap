# More of MapLibre's render tests

What vmap drew differently from MapLibre GL JS 6.23.1 in its render tests, by
cause. Done on 2026-12-27 on Linux with a software GPU. [M] was measured, [R]
read in MapLibre's source or the style spec, [J] judged.

1,537 of the 1,778 tests in scope pass, 1,438 before in the same place, and
none newly fails [M]. Four tests follow a transition by the real clock (`mapbox-gl-js#2762`, `#2769`,
`#6706`, `background-color/transition`), and one of them is among the 98. The
floor is 1,529.

## Fixed

| Cause | Tests |
| --- | --- |
| Blend modes of fills, lines and rasters were not read | 47 |
| The sky's fog was drawn over terrain only, and the globe's air was laid over the map where MapLibre adds it | 17 |
| Heatmaps and circles that lie on the map stayed flat on the globe | 7 |
| Fills with rounded corners | 5 |
| Colours mixed in OKLab and OKLCH | 4 |
| Camera values in the filter of a symbol layer | 3 |
| Buildings: opacity by layer, ambient light, darker feet, nearest patterned walls | 5 |
| Lines: offset at sharp corners, pattern length between whole zooms | 3 |
| Icons fitted to text, anchors read from features, fills of lines, and others | 7 |

Pictures at an angle lie on the globe and on raised ground too: 0.134 and 0.091
of the picture was wrong, 0.003 and 0.015 now, above the tests' 0.00025 [M].

## What still fails, 242

- **About 130 are edges, shades and fonts [J].** 86 are listed as `equal` in
  `tool/render_suite_exceptions.tsv`; 46 more differ by less than 0.002.
  MapLibre's test pictures are drawn without smoothing of edges, vmap's
  with it [R].
- **Deliberate, 9.** Dashes on a gradient line keep the lengths the style gives
  (7), and a heatmap below opaque layers is hidden (2).
- **Features vmap lacks.** `font-faces` (3), a pitch beyond 90 degrees (3), the
  `identity` projection (5), blend modes over raised ground (3), and a
  picture inside a text that an icon is fitted to (1).
- **Not to be passed, 3.** The globe with raised ground in
  `vertical-perspective`, `fog-transition` and `symbol-circle-zoom-10`: the
  expected pictures carry a rough sine ([globe-hills.md](globe-hills.md)).
- **Faults left.** The globe at zoom 20, where numbers run out of digits,
  fog on the skyline of raised ground, dash lengths along lines with an offset,
  dashes from a feature's property, patterns on buildings with raised ground or
  a see-through layer, and labels that lie on a map tilted and turned at once.
- **A quirk not copied.** `line-miter-limit/global-state` draws what is left
  when a byte overflows in MapLibre [R].

`icon-overlap/always` and `icon-pixelratio-mismatch/default` used to fail in a
small group. Alone and as a pair they pass [M].

## What it costs

Paris, Erbil and the globe, whose styles use none of this in view, draw the same
number of times and hold the same textures as before. The time to paint a moving
frame changed by less than repeats of one build differ by, 10 percent [M].
New York, tilted by 72 degrees under a style with a `sky`, takes one or two
draws more for the fog and by the middle of the runs about 5 percent more time,
which is within that spread too [M].
The shaders a web page loads grew from 41 to 43 KB compressed, and those of
other platforms by 3 to 4 percent [M].

- Each blended layer takes up to two more textures of the map's size, one for
  it and one for what lies above, and the canvas lays them together [R].
- Fog over flat ground is one more draw, only where the style has a `sky` and
  the map is tilted by more than 60 degrees [R].
- Heatmaps that lie on the globe take 16 corners for each point, not 4 [R].

Not seen on a real phone: the speed of blended layers and of the fog.
In Chrome 13 scenes of `tool/browsers.sh` are right, and a style with fog, blend
modes, rounded fills and a heatmap on the globe looks as it does in MapLibre GL
JS beside it [M]. Firefox and Safari were not tried.
