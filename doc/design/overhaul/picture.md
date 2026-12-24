# Picture review

What the map looks like, what it can do, and what to change. Written
2026-12-24 at vmap 0.31.2, branch `linux-gpu-tests`. No engine code was
changed.

Each claim is marked: **[M]** measured or drawn for this review, **[R]** read
in source or documentation, **[J]** judged.

## Result

1. **Flat maps are done.** Over real cities vmap and MapLibre GL JS 6.19 draw
   the same picture: Manhattan and Berlin with no differing pixel above the
   test threshold, London 0.07%, Paris 0.08%, the Amalfi coast 0.03% [M].
2. **Raised ground has two faults in ordinary styles.** Hillshade ignores
   `hillshade-illumination-anchor`, and over terrain every raster and
   hillshade layer is drawn under all vector layers, whatever the style's
   order. The same view then differs from MapLibre by 41 to 84% of pixels
   [M]. No render test catches either.
3. **The reference has moved.** The suite is pinned to 6.14.0. MapLibre is at
   6.23.1 and since then has wall ambient occlusion, ambient light, fog
   without terrain, a better globe atmosphere, layer blend modes, rounded
   fills and OKLab colour. vmap passes 23 of the 143 tests added since [M].
4. **The next step in looks is light.** Buildings are grey boxes in both
   engines. Ground shadows were tried here: 22 added lines, one more draw
   per building tile, and the largest visible gain found in this review [M].
   MapLibre's style spec already names `light.shadow-intensity` and eleven
   roof shapes, and lists no SDK that draws them [R]. vmap can be first, in
   the standard's own words.
5. **The default style undersells the engine.** It has no 3D buildings, no
   sky and no terrain [R]; tilted over Manhattan it is an empty grey plane [M].
6. **vmap already beats MapLibre in three visible places**: Kurdish text,
   buildings to the far edge of a tilted view, and labels hidden behind
   buildings [M].

## How it was looked at

- MapLibre's render tests on the GPU renderer, Linux, software Vulkan or
  OpenGL ES through Impeller. Two suites: the pinned 6.14.0 commit and
  6.23.1.
- 37 still views at 640 by 440, pixel ratio 2, drawn by vmap and, except for
  the four of the built in style, by MapLibre GL JS 6.19.0. Styles: OpenFreeMap Liberty, Bright,
  Positron, vmap's light and dark, and MapLibre's test styles over Mapbox
  Streets fixture tiles. Four views were drawn again with 6.23.1.
- Three filmed moves of 25 to 31 frames: a pan, a zoom and a turn.
- Percentages are pixels past the render suite's own colour threshold.
  Far buildings were off for them, as the suite has it.
- The tools and the shadow experiment are on the branch
  `throwaway/picture-experiments`, in `tool/picture_review`,
  `bench/lib/shoot.dart` and `lib/src/gpu/gpu_map_pass.dart`. It is not for
  merging.

Mapbox Standard, Google Maps and Apple Maps could not be drawn here: they
need keys or their own devices. What is said of them is read, and the
judgement of their looks is from general knowledge, not side by side.

## The real views

| View | Differs | What is different |
| --- | --- | --- |
| Manhattan flat, Berlin flat | below threshold | nothing |
| London, Paris, Amalfi flat, Europe at zoom 4.6 | 0.03 to 0.16% | nothing seen |
| San Francisco 3D, night, route | 0.10 to 0.39% | edges |
| Globe, Liberty and a relief style | 0.55 to 1.2% | rim, one or two labels |
| Manhattan, Paris and Dubai tilted | 1.1 to 1.9% | vmap hides labels behind buildings |
| Erbil tilted | 1.8% | vmap's Kurdish is right, MapLibre's is not |
| Tokyo flat | 4.3% | Japanese names (below) |
| Terrain, hillshade over the land fills (Amalfi, Zermatt, Himalaya) | 41 to 65% | both hillshade faults |
| Matterhorn from terrain tiles only | 58% | the light comes from the wrong side |

## What looks worse than MapLibre

In the order a user would notice.

### 1. Hillshade over terrain, wrong order. Rework

- **What:** `Drape` draws the backgrounds and all rasters first, then the
  vector runs (`lib/src/gpu/terrain_drape.dart`, the `index == 0` loop) [R].
  A hillshade placed above the land fills disappears under them. The flat
  map does it right [M].
- **Proof:** the Himalaya view differs by 61% with the shade above the
  fills and by 0.93% with it below, all else equal [M].
- **Who:** anyone with a satellite, hillshade or relief layer between vector
  layers on raised ground. The README and the demo put the shade under
  `water`, above the land fills [R].
- **Cost:** small to medium. The groups that `runOpacity` already splits
  need to be split at raster runs too. **Risk:** more passes into the atlas
  on Vulkan, where a texture keeps its first pass's shape.

### 2. Hillshade light does not turn. Rework

- **What:** `hillshade-illumination-anchor` is never read [R]. Its default,
  `viewport`, turns the light with the map; vmap's always stays with the
  ground.
- **Proof:** Matterhorn from the north, bearing 170: 58% differs with the
  default, 0.98% with the anchor set to `map` [M].
- **Cost:** small if the shade is computed again as the map turns, but that
  redraws every tile on every turn frame. Shading in a fragment shader from
  the height texture removes that cost and the CPU copy. **Risk:** low.
- A light fixed to the ground looks calmer while turning [J]. Follow the
  spec, and set `map` in vmap's own styles.

### 3. No fog without terrain. Rework

MapLibre fades flat ground into the fog colour since 6.22 [R]. In vmap only
raised ground fades; the flat horizon is a hard line [M]. Four of the new
`sky` tests fail on it, and nine that used to pass fail against the new
pictures [M]. Cost: small to medium, one term in the flat, building and
globe shaders. Risk: fragment cost on phones, to be measured on one.

### 4. Globe rim. Rework

6.23 draws a thin blue atmosphere where vmap, as 6.19 did, washes the edge to
white [M]. Heatmaps and circles on the globe are drawn at the wrong size or
overlap wrongly (below). Cost: small for the atmosphere.

### 5. Japanese and Chinese names. Rework

- Street names on steep roads lie on their side; MapLibre stands each letter
  upright. Seen on an ordinary street in Shinjuku [M]. The roadmap calls this
  "about 8 tests", but it is every steep street in Tokyo.
- Where the style asks for italics, MapLibre slants local CJK glyphs and vmap
  does not [M]. Upright is the better typography [J]: keep it.
- A Khmer name in MapLibre's tests is not drawn at all [M]
  (`regressions/mapbox-gl-native#11729`). The cause was not traced; it may be
  the fonts of the test machine.

### 6. Edges on the web. Not checked

The web renderer never multisamples [R]. MapLibre's default has it off
too. How roof edges shimmer on a real screen needs a browser with a GPU.

## What looks better than MapLibre: keep

- **Kurdish and Arabic.** MapLibre with its right-to-left plugin breaks
  "Hewler" and "Kurdistan" in Kurdish script; vmap joins them correctly [M].
- **Far buildings.** Dubai at pitch 72 keeps its skyline to the horizon; with
  MapLibre's rule the far half is empty ground [M].
- **Occluded labels.** MapLibre writes "Fulton Street" across a tower that
  hides it; vmap leaves it out [M]. One caution: at pitch 70 over Manhattan
  most station icons vanish. An app's own icons need a way to opt out:
  Mapbox's `icon-occlusion-opacity` [R].
- **Tile fades.** MapLibre swaps vector tiles at once, vmap fades them [R].

## Labels while the map moves

- **Pan**, 30 steps of 6 by 4 pixels over Chicago at zoom 13.4: each frame,
  shifted back, equals the one before it, for both engines [M]. No shimmer,
  no jumping name.
- **Zoom** from 13 to 14.2 over 25 frames: the engines differ by 0.00 to
  0.14% of pixels at each step, so names come and go at the same moments [M].
- **Turn** by 75 degrees at pitch 55: 0.33 to 0.57% apart, mostly icons
  missing on the MapLibre side because its test sprite has no 2x file [M].
- Not checked: a fast fling with tiles arriving from a slow network, and
  anything at 120 Hz. Both need a phone.

Verdict: keep placement as it is. The engine review owns its cost.

## Against the best maps of today

| | vmap | MapLibre 6.23 | Mapbox Standard | Google, Apple |
| --- | --- | --- | --- | --- |
| Shadows | no | named in the spec, not built [R] | yes [R] | yes in their detailed cities [J] |
| Ambient occlusion | no | walls [R] | walls and ground [R] | yes [J] |
| Time of day | by hand, one light | one light plus ambient [R] | dawn, day, dusk, night [R] | day and night, Apple's with moonlight [R] |
| Lit windows, glowing roads | no | no | `*-emissive-strength`, flood light [R] | yes [J] |
| Roofs | flat | 11 shapes named, not built [R] | `building-roof-shape`, facades [R] | modelled [J] |
| Landmarks, trees | no | through custom layers | 3D models [R] | yes [R] |
| Water | flat colour or pattern | same | flat [J] | subtle depth or shine [J] |
| Lanes, crossings | tile data lacks them [J] | same | in part [J] | yes [R] |
| Weather | no | no | `rain`, `snow` in the spec [R] | no [J] |
| Kurdish shaping | right [M] | wrong in 6.19 [M] | not checked | not checked |

By part:

- **Light and shadows.** One directional light, no shadow, no ambient
  darkening. This is the gap everyone sees. *Add.*
- **Buildings and roofs.** Correct boxes. OpenFreeMap's tiles carry height,
  base and colour, and no roof shape [M, read from its TileJSON], so roofs
  only show with other tiles. *Add after light, with a data source chosen
  first.*
- **Water.** One flat colour. A shoreline gradient and a faint sun glint are
  possible in the fill shader, but MapLibre has no such property and it is
  a matter of taste. *Later, off by default.*
- **Terrain.** Shape is right; shading is not (above). *Rework.*
- **Sky.** Matches 6.19. Add fog on flat ground. *Rework.*
- **Night.** `VmapStyle.dark` is a recoloured day map. Tilted, its roads are
  hard to tell from the ground [M]. A coloured light on MapLibre's formula
  turned the buildings violet [M]; ambient light fixes that. *Rework.*
- **Anti-aliasing.** Fine at pixel ratio 2. *Keep.*
- **Transitions.** Tiles, labels and paint changes fade. A whole new style
  does not cross-fade. *Keep; add a style cross-fade with light presets.*

### The default style

`builtin_style.dart` has a `building` fill and no `fill-extrusion`, no `sky`
and no `light` [R]. Tilting it, the first thing a new user tries, shows a
flat plane, and past pitch 60 an unpainted strip where the sky should be [M].
Flat, over Erbil and the Louvre, it is clean but pale: roads and ground are
both near white. **Rework:** 3D buildings, sky, fog, stronger road contrast,
and a night version made with light. Cost small, risk low, though every
app on the default style changes its look.

## The shadow experiment

Each building tile is drawn once more before the buildings. The vertex
shader slides every vertex along the sun's direction by its height and lays
it on the ground, and the stencil lets each pixel darken once.

- 22 added lines in one Dart file and one shader; no new pipeline, texture
  or vertex data [M].
- Cost: one draw per building tile and layer, so building vertex work
  doubles, plus one clear of the stencil [R]. Frame time was not measured; it
  needs a phone.
- It looks right on flat ground from above and at pitch 60, and also gives a
  plain top-down map depth [M].
- What it cannot do: fall on other buildings, or follow a slope. On hills
  parts of the shadows are lost [M].
- A shadow map does both but needs a second depth pass, a sampled depth
  texture and filtering, and must respect the one pass per texture rule on
  Vulkan. flutter_scene has cascaded shadow maps on Flutter GPU [R], so it
  can be done.

**Recommendation:** ship the projected shadow first behind
`light.shadow-intensity`, zero by default as the spec says, on in vmap's own
styles. Try a shadow map only when models and terrain need it.

## The failing render tests, by what a user sees

The run here: 1,413 of 1,730 pass, 1,407 of the 1,636 in scope, 1,399 of the
1,519 that must pass (floor 1,391) [M].

**The headline number needs a fix.** README and ROADMAP call 1,519 the tests
that apply or are in scope. It is the count after 117 exceptions are also
taken out. In scope it is 1,636, so 86%, not 92%.

The 229 in-scope failures:

| Group | Tests | A user would notice | Verdict |
| --- | --- | --- | --- |
| Text: upright CJK on roads, vertical labels, sections with their own colour inside a joined letter, missing Khmer | 26 | yes, in East Asia | fix first |
| Raised ground: hillshade peak, tilted image, sky blend, gaps between tiles | 11 | yes | fix with the two hillshade faults |
| Globe: heatmaps too small, circle strokes striped, images not drawn right, pattern size at the date line | 17 | yes, on data maps | fix |
| Patterns, gradients, mitres | 12 | with patterned buildings or a stepped route gradient | fix the gradient and pattern ones |
| Labels and icons moved by a pixel or less, mostly | 65 | no | leave |
| Edge pixels and shade | 80 | no | leave |
| Quirks not copied, identity projection, pitch past 90 | 18 | rarely | leave |

So about 66 of 229 matter, and 145 are not worth work by themselves. Entries
in the exceptions file marked `equal` differ by up to 9.4%
(`projection/globe/hillshade`), too much to file under edge pixels unseen. Groups were made
by test name and by looking at 54 of the pictures, not all 229.

Against 6.23.1: 1,423 of 1,873 pass. Of 143 new tests 120 fail: 56 blend
modes, 13 fog, sky or atmosphere, 5 rounded fills, 4 ambient occlusion,
4 OKLab colour, 3 camera filters, 2 ambient light, 2 per-building opacity, and
31 others. 15 tests that passed now fail, 9 of them because the sky's
expected pictures have fog. [M]

**Recommendation:** move the pin to 6.23.1 as the first step, with the floor
set again from a macOS run, and move it every month. A check of the style
spec's property list against the strings in `lib/` found these missing [M]:

- since the pin: `*-layer-blend`, `fill-rounded-corner-distance`,
  `fill-extrusion-ambient-occlusion-*`, `light.ambient-*`,
  `light.shadow-intensity`, `fill-extrusion-roof-*`, `interpolate-oklab`,
  `interpolate-oklch`, `bearing`, `distance-from-camera`, `sparse`,
  `heightMode`, `heatmap-geometry-mode`;
- before it: `hillshade-illumination-anchor`, `symbol-avoid-edges`,
  `icon-keep-upright`, `font-faces`.

`doc/style-support.md` does not list the four older ones as missing except
`font-faces`. That check belongs in CI: a few lines that fail when the spec
gains a name vmap neither reads nor lists.

## Features

Sizes: S is days, M a week or two, L more [J].

| Feature | Who needs it | What it asks of the engine | Size | Verdict |
| --- | --- | --- | --- | --- |
| Custom GPU layer | data visualisation, weather, games, every feature below | a public hook inside the map's pass between two style layers: matrices, depth and stencil state, sample count, and a way to ask for a frame | M | add, first |
| glTF models | delivery, vehicles, real estate, landmarks | the hook, plus a shared depth buffer and the map's light; loading from flutter_scene | L | add, as a separate package |
| Moving things | delivery, transit, fleets, fitness | positions outside the GeoJSON path, updated each frame without building tiles; heading; a camera that follows | M | add |
| Route line | anyone who draws a way from A to B | trim, border and opacity behind buildings as line properties | M | add |
| Navigation | driver apps | the two above, map padding, a camera mode; routing and voice stay outside | L | a package on top, later |
| Indoor maps | airports, malls, campuses, hospitals | levels: a style state that filters quickly, with a fade between floors, and cut-away buildings | M | recipe first, engine later |
| Styling past the spec | brand and design teams | light presets, emissive colour, per-layer shader | M | add presets; hold shaders |

Notes on each:

- **Custom layer.** MapLibre GL JS has one in WebGL; in MapLibre Native it
  takes C++ or raw platform graphics code [R]. In Flutter the hook would be plain Dart and shaders on
  every platform. The danger is freezing internals in public API: give it
  its own small view of matrices and pass, marked experimental while
  Flutter GPU is a preview. The pass is held open until labels are placed,
  so the hook has a natural place.
- **glTF.** flutter_scene can draw into a target the caller owns since
  0.24.4 and runs on Flutter 3.47.6 since 0.25.1 [R]. The hard part is depth.
  vmap's depth texture lives only in tile memory on phones, so a second pass
  cannot read it [R]. Either models draw inside the map's own pass, or that
  depth must be stored. *Prove this with one car behind one building before
  promising anything.* Mapbox's Flutter SDK has a model layer [R]; the
  MapLibre packages for Flutter showed none in a search.
- **Moving things.** Today a changed overlay cuts its GeoJSON into tiles
  again [R]. Markers are widgets with no height, no heading and no hiding
  behind buildings [R]. Add one instanced layer whose buffer the app writes:
  position, heading, scale, image or model.
- **Route line.** Take Mapbox's names, `line-trim-offset`, `line-border-*`,
  `line-occlusion-opacity`, as decision D13 already says. A gradient route
  already matches MapLibre [M]. Progress then becomes one uniform a frame.
- **Indoor.** MapLibre's indoor plugins filter features by a `level`
  property [R]. The parts exist in vmap: `global-state` is read. Measure how
  long a filter change takes before building anything.
- **Shaders per layer.** Powerful, and it ties the public API to the packed
  vertex format. Hold until the custom layer has users.

## More than a port of MapLibre

Being level with MapLibre is needed for trust but gives nobody a reason to
move. Four things would, each resting on what vmap has and MapLibre's Flutter
packages cannot easily copy [J]:

1. **The best looking free map in Flutter, with no setup.** Shadows, ambient
   occlusion, fog, dawn to night, in the default style, over free tiles.
2. **Your own 3D in Dart.** Custom layers, models and moving things, one
   code base for phones, desktop and the web.
3. **Every script right.** Already ahead for Kurdish; add upright CJK, Khmer
   and Indic scripts.
4. **Widgets and map in one frame.** Markers, labels and app widgets that
   never lag the ground.

## Verdicts

| Part | Verdict | Gain | Cost | Risk |
| --- | --- | --- | --- | --- |
| Flat fills, lines, circles, patterns | keep | matches MapLibre | none | none |
| Label placement and shaping | keep, add upright CJK on roads | Japan, China, Taiwan | M | the Kurdish and Arabic results must hold |
| Far buildings, label occlusion, tile fade | keep, add an opt-out for icons | already better | S | low |
| Hillshade and terrain layer order | rework | mountains look right | S to M | passes on Vulkan |
| Sky, fog, globe rim | rework to 6.23 | no hard horizon | S to M | fragment cost |
| Building light | rework: ambient, wall occlusion, ground shadow | largest visible gain | M | vertex work doubles |
| Built in light and dark styles | rework | first impression | S | apps see a new look |
| Render suite pin and the number quoted | rework | honest measure | S | the pass rate drops at first |
| Exceptions marked `equal` | rework: look at each again | hidden gaps show | S | none |
| Layer blend modes | add late | few users | M | extra passes |
| Fixes for tests off by a pixel | remove from the plan | time | none | none |

Order proposed: pin and spec check; the two hillshade faults; light, shadow
and fog; the default styles; custom layer; route line and moving things;
models; roofs.

## Not checked, or needs a device

- Frame time, heat and memory of any effect here: a phone, Android and iOS.
- Shimmer at pixel ratio 1 and on the web: a real browser and screen.
- Side by side pictures with Mapbox, Google and Apple.
- vmap on macOS and Windows; all pictures here are from Linux with a
  software driver.
- The shadow experiment with several building layers, on the globe, or with
  tiles standing in for others.

## Sources

- MapLibre style spec 27.7.0, npm `@maplibre/maplibre-gl-style-spec`, and
  [MapLibre GL JS changelog](https://github.com/maplibre/maplibre-gl-js/blob/main/CHANGELOG.md).
  Open work: [shadows](https://github.com/maplibre/maplibre-gl-js/issues/8830),
  [roofs](https://github.com/maplibre/maplibre-gl-js/issues/9203),
  [ground occlusion](https://github.com/maplibre/maplibre-gl-js/issues/6482).
- MapLibre Native: [plugin layers](https://maplibre.org/news/2025-06-02-maplibre-newsletter-may-2025/),
  [custom drawable layers](https://maplibre.org/news/2025-03-03-maplibre-newsletter-february-2025/).
- Mapbox style spec 14.37.1, npm `@mapbox/mapbox-gl-style-spec`;
  [Mapbox Standard](https://docs.mapbox.com/map-styles/standard/guides);
  [model layer for Flutter](https://docs.mapbox.com/flutter/maps/examples/model_layer/).
- Google: [immersive navigation, 2026-03-12](https://9to5google.com/2026/03/12/google-maps-immersive-navigation).
  Apple: [Maps](https://www.apple.com/maps/),
  [night mode](https://www.phonearena.com/news/apple-maps-detailed-city-experience_id149330).
  The pages in these three lines were read as search extracts.
- [flutter_scene changelog](https://github.com/bdero/flutter_scene/blob/master/packages/flutter_scene/CHANGELOG.md).
- Indoor: [maplibre-gl-indoorequal](https://github.com/indoorequal/maplibre-gl-indoorequal),
  [map-gl-indoor](https://npmjs.org/package/map-gl-indoor).
