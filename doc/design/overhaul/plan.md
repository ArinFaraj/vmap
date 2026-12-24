# Overhaul plan

Written 2026-12-24 for vmap 0.31.2 (`cbf9baa`), from three reviews:
[engine](https://github.com/ArinFaraj/vmap/blob/overhaul/engine-review/doc/design/overhaul/engine.md),
[picture](https://github.com/ArinFaraj/vmap/blob/overhaul/picture-review/doc/design/overhaul/picture.md) and
[package](https://github.com/ArinFaraj/vmap/blob/overhaul/package-review/doc/design/overhaul/package.md).
Their strongest claims were checked again first. No engine code was changed.

Marks: **[M]** measured for this plan, **[E]** **[P]** **[K]** measured in the
engine, picture or package review and not repeated, **[R]** read, **[J]** judged.

## In a sentence

**vmap should be the map engine a Flutter app picks because it looks best with
no setup, lets the app put its own 3D and widgets in the map in plain Dart, and
says so when something fails.**

The base stays: the renderer, the workers, the text shaper and the one
declarative widget are sound. Nothing is rewritten from zero. The work is in
labels, geometry size, light, the public API and offline.

## What the second check changed

Confirmed:

| Claim | Result here |
| --- | --- |
| Render suite: 1,399 of 1,519 must-pass tests | 1,400 of 1,519; 1,408 of the 1,636 in scope, which is 86%, not the 92% the roadmap gives. The same eight exceptions now pass [M] |
| Package defects 1, 2, 3, 6, 7 and 9 | All six reproduced with the review's tests [M]. Defects 4 and 5 are plain in the source [R]. Defect 8 was not repeated |
| Over terrain, hillshade ignores its place in the style | Shade above the land fills and shade below them give the same picture, 0.0% of pixels apart. On the flat map they differ by 41% [M] |
| Hillshade light does not turn | `hillshade-illumination-anchor` appears nowhere in `lib` [R] |
| Building vertices fit in 24 bytes | Ten Paris tiles go from 97 to 45 MB; no pixel differs by more than 8 of 255 there, 0.01% do over New York [M] |
| In Chrome the engine's own work is level with MapLibre's | Paris, pitch 60, two runs: 5.4 and 6.9 ms a frame with the bitmap step left out, MapLibre 6.4 and 6.7. With the step 17.0 and 15.9. Time from frame to frame did not improve without it [M] |
| The first full picture on the web is about three times slower | Flat Paris, two loads each, draw calls off: 4.9 and 5.1 s, MapLibre 1.7 and 1.9 [M] |
| `light.shadow-intensity` and roof shapes are in MapLibre's spec and drawn by no SDK | Spec 27.7.0 says so [R] |
| maplibre 0.5.0 covers all six platforms, published 2026-12-22 | pub.dev says so [R] |

Corrected:

1. **Labels are not always the main cost.** Leaving out symbol layers saves
   65% of a moving frame on flat Zurich and 56% on tilted Paris, but only 27%
   on New York at pitch 72. There 3.4 of 4.6 ms are left, with 389 draws and
   898 uniform binds [M]. Binds matter more than the engine review ranks them.
2. **Buildings are heavier than Zurich shows.** Ten Paris tiles at zoom 14
   hold 134 MB, 97 of them building vertices [M]. The review's Zurich tiles
   hold 74.5 MB. Packing buildings moves up to the first round.
3. **The projected ground shadow is not enough by itself.** It looks good over
   low houses and open ground. Between towers it is hard to see: with a low
   sun and solid buildings it changes 4% of pixels over New York and 2% over
   Paris [M]. Shadows on walls and roofs are what is missing there. So the
   light step is judged on three fixed views, and a shadow map gets a trial.
4. **Street names are written across towers.** The picture review says labels
   behind buildings are hidden. That holds for icons and point labels only: `labels.dart` leaves
   street and area names up on purpose [R], and over New York they run across
   the faces of solid buildings [M]. It is a question of taste, in decision 3.
5. **The uncapped race in Chrome is out of date.** The figures the engine
   review quotes are from 0.30.0 and are no longer in the changelog. 0.31.0
   then cut WebGL calls by about 40% [R]. The gap has to be measured again
   before anything is built on it.

Two smaller ones. Cached tiles are dropped when a TileJSON names a new
address (`worker.dart`), so only sources with a fixed address go stale [R].
And vmap submits 4.8 million indices for the New York view where MapLibre
submits 2.0, mostly far buildings [J], though with 348 draws against 1,067
[M]. What that costs a phone is not known.

## Verdicts

### Keep

| Part | Reason |
| --- | --- |
| One vertex stream per tile with paint slots, the buffer heap, one pass a frame, stencil clipping | A third of MapLibre's draws and WebGL calls [M] |
| Tile loading, decoding, tessellation, tile cover, cross-fade | Correct in the suite and cheap [E] |
| Camera, gestures, frame scheduling, shader warm-up | No fault found [E] |
| Text shaper and bidirectional text | Kurdish is right where MapLibre is wrong [P] |
| Far buildings, icons hidden behind buildings, tile fades | Better than MapLibre [P]. Icons get an opt-out |
| `Vmap` as one declarative widget, `VmapController`, widget markers, `LatLng`, gesture options | What users of the other packages ask for [K] |
| Canvas renderer, frozen | 1,272 lines, 2% of the library [E], and the only way to draw on Android 9, Vivante and browsers without WebGL2 |
| The render suite and its floor | The only honest measure of correctness |

### Rework

| Part | Change | Gain | Cost | Risk |
| --- | --- | --- | --- | --- |
| Failures | Nine defects fixed, each with a test | README promises become true | S | Low |
| Suite pin and quoted number | MapLibre 6.23.1, checked against the spec's names | Gaps show themselves | M | The rate drops at first |
| Terrain drape | Rasters keep their place in the style; hillshade light follows its anchor; second atlas only when needed | Mountains right; up to 67 MB | M | Passes per texture on Vulkan |
| Vertex and index formats | 24 bytes for buildings, 16 for fills and lines, 16 bit indices | Half the tile memory | M | Patterned buildings need a second format |
| Tile stream assembly | Written once, not built and copied | Up to a quarter of city build time [E] | M | Low |
| Light and sky | Ambient light, wall occlusion, ground shadow, fog without terrain, thin globe rim | The gap everyone sees | L | Fragment cost on phones |
| Default styles | 3D buildings, sky, clearer roads, night made with light | First impression | S | Every app on them looks different |
| Draws and binds | Outlines in the stream; one binding set per tile | 898 to under 300 binds | M | Low |
| Label placement | Waits for its fade; sorting only when the set changes | About 1 ms on most moving frames [E] | M | Labels settle later |
| Disk cache and offline | A size limit; named regions with terrain, glyphs and sprites | Offline that works | M | Tiles shared by two regions |
| Workers | One pool for all sources | Less start-up with several sources | M | Cancelling is per source |
| Public API | One list of settings by lifetime, taps on the data, errors that say if they retry | Mistakes the compiler finds | L | Breaks most apps once |
| Accessibility | A node per marker, text scale, reduced motion | Usable with a screen reader | S | Low |
| Tests and CI | GPU tests and suite on Linux for each pull request; README samples compiled | Faults found before merging | S | Longer CI |

### Replace

| Part | By | Reason |
| --- | --- | --- |
| Glyph quads written every frame | Glyphs kept on the GPU and one small record a label | Without symbols a moving frame writes 66 to 86% fewer bytes on Zurich, Paris and New York [M] |
| `VmapOverlay` maps as the first way to add data | Typed data, with JSON still possible | A misspelt key is silent today [M] |
| `featureStates` and `tappableLayers` | States and taps on the data itself | Both name by string something declared elsewhere |
| `downloadRegion` on the controller | `VmapOffline`, which needs no map | It throws without a map [M] and leaves out terrain [R] |

### Remove

| Part | When |
| --- | --- |
| `web_worker.dart` and engine details from the public API | With the new API |
| The old names | One release after they are deprecated |
| Work on tests off by a pixel (about 145) | Now; they stay listed as exceptions |
| The branch `text-pipeline-later`, already merged | Any time, by the owner |

### Add

Custom GPU layers, a layer for moving things, the route line, glTF models in a
package of their own, typed data, user location, camera limits, compass and
scale bar. Held back: shaders per style layer, layer blend modes, roofs (free
tiles carry no roof shapes [P]), indoor maps and weather.

## Target numbers

Counts, bytes and same-machine ratios can be checked on Linux with a software
GPU. Times on it only compare builds. "Views" are the fixed ones: flat Zurich
16, flat Paris 14, Paris 16.5 at pitch 60, New York 15.7 at pitch 72, Erbil
15.7 at pitch 60, a terrain view and the globe.

| What | Today | Target | Measured by |
| --- | --- | --- | --- |
| Ten Paris tiles on the GPU | 134 MB [M] | 70 MB or less | Fixed views tool (step 1A) |
| Bytes written a moving frame, Paris tilted | 436 KB, 103 without symbols [M] | 130 KB | Same |
| Dart heap a moving frame, Paris tilted | 1.5 MB [M] | 0.5 MB | Same |
| Labels' share of a moving frame, Paris tilted | 56% [M] | 25% | Same, same run |
| Uniform binds, New York | 898 [M] | 300 | Same |
| Draws, New York | 389 [M] | 250 | Same |
| First full picture on the web against MapLibre | 2.7 to 2.9 times [M] | 1.5 times | `load.js` of the engine experiments, moved into `tool/` |
| MapLibre 6.23.1 suite, all tests | 1,423 of 1,873 [P] | 1,510 at 1.0 | `tool/render_suite.sh --gpu` |
| Named faults a user would notice | 66 tests [P] | 10 or fewer | The same run, by the list in the picture review |
| Package defects open | 9, six of them reproduced [M] | None | One test each |
| Size vmap adds to a Linux app, compressed | 1.5 MB [K] | 1.8 MB with all of this | Release builds, as in the package review |
| Moving frames on a middle phone | Not known | 99% within the screen's rate | `tool/bench_device.sh`, a phone |
| Peak memory of the tour on a phone | 475 to 523 MB on two phones at 0.30.0 [R] | 350 MB | Same |

The targets are judged from what the experiments reached: buildings 45 MB,
indices about 10 and fills about 11 make 66 MB for Paris.

## Steps

Four rounds of up to four steps. Steps in one round share no file. A round
starts when the last one is merged and its numbers are taken.

Rules for every step:

- One branch each, from an integration branch `overhaul/next`, which starts at
  `linux-gpu-tests`. Nothing reaches `main` until the owner says so.
- `tool/check.sh --gpu` passes and the suite stays at or above its floor.
- New tests go in new files. An existing test file belongs to the step that
  owns the code it tests.
- `CHANGELOG.md`, `README.md`, `ROADMAP.md` and `lib/vmap.dart` are edited
  when a round is merged, from the lines each step hands over. The exceptions
  are named below.
- A step that needs a file it does not own stops and says so.

Sizes [J]: S under 300 changed lines, M to 1,500, L above.

### Round 1: true, right and smaller

| Step | Files | Accepted when | Size, risk |
| --- | --- | --- | --- |
| **1A Measure** Pin 6.23.1. A check that every name in the spec is read or listed as missing. The fixed views tool with counts and bytes. GPU tests and suite on Linux for pull requests | `tool/`, `bench/`, `.github/`, `doc/style-support.md`, the numbers in `README.md` and `ROADMAP.md` | The table above comes from one command. The new floor is taken from a macOS CI run. The eight passing exceptions are gone. CI fails on an unknown spec name | M, low |
| **1B Nothing silent** Defects 1 to 4, 6, 7, 9, and the crash without a `Directionality` | `platform/io.dart`, `tiles/worker.dart`, `tiles/pmtiles.dart`, `style/style.dart`, `style/style_loader.dart`, `camera/bounds.dart`, `camera/map_camera.dart`, `options.dart`, `engine.dart`, `widget/` | Each has a test that fails on 0.31.2 | S to M, low |
| **1C Mountains** Layer order over terrain, the hillshade anchor, the second atlas made on demand | `gpu/terrain_drape.dart`, `raster/`, `style/raster_style.dart` | Shade above and below the fills differ over terrain; the Zermatt and Matterhorn views are within 2% of MapLibre at rest; no second atlas in Liberty | M, medium |
| **1D Smaller tiles** Packed buildings with a second format for patterns, then fills and lines, 16 bit indices, streams written once | `tiles/extrusion.dart`, `tiles/gpu_stream.dart`, `tiles/gpu_geometry.dart`, `tiles/tile_builder.dart`, `gpu/gpu_buffers.dart`, `gpu/gpu_pipelines.dart`, `gpu/gpu_uniforms.dart`, `gpu/gpu_map_pass.dart`, `shaders/gpu/building.*`, `shaders/gpu/map.*` | Paris at 70 MB or less; no fill-extrusion test lost; under 0.05% of pixels change on the views | M, medium |

In 1C the shade is computed again when the map stops turning. Shading in a
fragment shader, so it follows every frame, waits for step 3B, which owns the
pipelines.

### Round 2: look, labels, API, offline

| Step | Files | Accepted when | Size, risk |
| --- | --- | --- | --- |
| **2A Labels on the GPU**, first half: upright glyphs kept in buffers, a record a label, placement on a slower beat, sorting only on change. A switch to hide street names behind buildings, made public by 2C | `labels/`, `gpu/sdf_*.dart`, `shaders/gpu/sdf.*` | Written bytes on flat Zurich halved; suite text groups lose nothing; the filmed pan and zoom still match MapLibre | L, high |
| **2B Light** Ambient light, wall occlusion, `light.shadow-intensity`, fog on flat ground, globe rim | `gpu/gpu_map.dart`, `gpu/gpu_map_pass.dart`, `gpu/gpu_uniforms.dart`, `gpu/gpu_pipelines.dart`, `gpu/gpu_buffers.dart`, `gpu/frame_layers.dart`, `frame_painter.dart`, `canvas/atmosphere.dart`, `style/style_extrusion.dart`, shaders except `sdf` | The new fog, sky, ambient and occlusion tests pass. Three pictures (low houses, New York, hills) approved by the owner. A written trial of a shadow map says yes or no, with its cost | L, medium |
| **2C The new API shape** One list of settings by lifetime, limits, reasons for camera moves, `statusBuilder`, accessible markers that stand on raised ground, old names deprecated with `dart fix` data | `widget/`, `engine.dart`, `engine_options.dart`, `options.dart`, `errors.dart`, `style/style.dart`, `gestures/`, `camera/`, public libraries, `vmap_flutter_map/`, `example/` | Nine of the ten sample tasks run (typed data comes later); an app written for 0.31 still builds with only deprecation notes; markers and labels agree within a pixel over terrain | L, medium |
| **2D Offline** Named regions with terrain, sprites and glyphs, a cache limit, one worker pool | `tiles/tile_store.dart`, `tiles/offline.dart`, `tiles/worker.dart`, `tiles/pmtiles.dart`, `platform/`, `net/`, `style/style_resources.dart`, new `lib/src/offline/` | A region with terrain draws after a restart with no network; deleting one keeps tiles another needs; the cache stays under its limit | M, medium |

2D builds `VmapOffline` without the engine. 2C keeps `downloadRegion` as it is
and marks it deprecated.

### Round 3: your own things on the map

| Step | Files | Accepted when | Size, risk |
| --- | --- | --- | --- |
| **3A Labels on the GPU**, second half: names on roads kept too, upright Chinese and Japanese on steep roads | `labels/`, `text/`, `gpu/sdf_*.dart`, `shaders/gpu/sdf.*` | The label targets above; the 26 text faults down to 5 | L, high |
| **3B Fewer binds and the custom layer** Outlines in the stream, a binding set per tile, hillshade in a shader, then a hook inside the map's pass with matrices, depth and sample count | `gpu/`, except `sdf_*`, `raster/`, `tiles/gpu_stream.dart`, `render/`, `frame_painter.dart`, shaders except `sdf`, new `lib/custom_layer.dart` | Bind and draw targets. One lit box stands behind one building and in front of another on native and web, in under 100 lines of app code | L, medium |
| **3C Typed data** Classes generated from the spec, clusters, taps and states on the data | New `lib/src/data/`, its generator in `tool/`, `widget/vmap.dart`, `engine.dart`, `tiles/geojson.dart`, `tiles/query.dart` | Each type draws as its JSON does; task 3 and 5 of the package review run | L, low |
| **3D First impression** The new light and dark styles, compass, scale bar, user location | `style/builtin_style.dart`, `style/palette.dart`, new `lib/src/controls/`, `example/` | Default style tilted over New York and Erbil approved by the owner; each control has a test and an example page | M, low |

3B passes the custom layers in through `render/`; the parameter on `Vmap` is
added when the round is merged, since 3C owns `widget/vmap.dart`.

Location takes a stream of positions from the app, so vmap adds no permission
or plugin of its own.

### Round 4: reach, then 1.0

| Step | Files | Accepted when | Size, risk |
| --- | --- | --- | --- |
| **4A The web** Profile the workers, shorten the way to the first picture; change presenting only if the race says so | `gpu/gpu_shim/web/`, `platform/web*.dart`, `tiles/worker.dart`, `tiles/protocol.dart`, `widget/planes_view.dart`, `widget/page_plane*.dart` | 1.5 times MapLibre's first picture or better; no blank frame in three browsers | M, medium |
| **4B Routes and moving things** Trim, border and opacity behind buildings on lines; one instanced layer with position, heading and scale; a camera that follows | `gpu/`, except `gpu_shim/`, `shaders/`, `tiles/gpu_stream.dart`, `style/style_layers.dart`, `data/`, `camera/`, `widget/vmap_controller.dart`, `engine.dart` | Route progress writes one uniform a frame; 1,000 moving things rebuild no tile | L, medium |
| **4C Models** A package beside vmap that draws glTF through the custom layer | New `vmap_scene/` | A car hidden by one building and in front of another, lit by the map's light, on native and web | M, high |
| **4D Guides and the adapter** One guide a task, compiled in CI; example pages; the adapter ready to publish | `doc/`, `example/`, `vmap_flutter_map/`, `README.md` | A new user builds the three review apps from the guides without a snag | M, low |

After round 4: old names go, the beta channel of Flutter is in CI, every
platform has been run on a real machine, and 1.0 is a question for the owner.

Releases fit after each round. Round 1 has no break. Round 2 deprecates. The
first release without the old names comes after round 3.

## What needs a real device

| Needed | For | When |
| --- | --- | --- |
| Any desktop with a real GPU and Chrome | The uncapped race again: today's build, the page canvas build and MapLibre. No code is needed, only the `PAGE_CANVAS` switch on `overhaul/engine-experiments` and `tool/web_race.mjs` | Now; it decides part of 4A |
| Android phone on Vulkan, another on OpenGL ES | Baseline tour before round 1, then after each round: frames, heat, memory. Far buildings and shadows | Before round 1 is merged |
| iPhone or iPad | The same tour, returning from the background, VoiceOver | After round 2 |
| Mac | The suite's floor (CI has one), Metal binding sets, Safari | Rounds 1 and 3 |
| Windows machine | First run ever; a graphics card's own memory | Before 1.0 |

Everything else in the plan can be built and accepted on Linux.

## Risks to the whole

- **Flutter GPU is a preview.** A Flutter release can break vmap. CI on the
  beta channel is the only early warning.
- **Labels are the hardest step.** They decide most of the picture. That is
  why the work is cut in two, and why the first half must stand alone.
- **maplibre 0.5.0 closed much of the feature gap.** Platforms and terrain are
  no longer a reason to pick vmap. Look, size and Dart-only 3D are [J].
- **Depth on phones** lives only while a pass is drawn, so models must draw
  inside the map's own pass. Step 3B proves this before 4C starts.

## Decisions for the owner

1. **Start round 1 as written, on `overhaul/next`?**
   Recommended: yes. It breaks no API, and every later step needs 1A and 1D.
2. **Break the API once, on the way to 1.0?**
   Recommended: yes, with one release where old and new names both work. There
   are few users today (1,163 downloads in 30 days [M]), so it will never cost less.
3. **Should the default map change its look?** 3D buildings, light, fog and
   ground shadows on by default, and street names hidden behind buildings.
   Recommended: yes to all, approved from pictures in 2B and 3D. Styles that
   an app brings keep MapLibre's look.
4. **What is the oldest device 1.0 promises?**
   Recommended: Android 10 with OpenGL ES on the GPU renderer; the canvas
   renderer stays frozen for older ones. Requiring OpenGL ES 3 could shrink
   vertices further, but wait for phone numbers before dropping any device.
5. **Do models live in a package of their own on flutter_scene?**
   Recommended: yes, `vmap_scene`. The engine stays small, and its only new
   promise is the custom layer, marked experimental while Flutter GPU is a
   preview.

## How the check was done, and what was not checked

- Flutter 3.50.4 on Linux, OpenGL ES through a software driver, four cores.
  OpenFreeMap tiles of 2026-12-20 with the Liberty style, 1280 by 800 at a
  pixel ratio of 2 (1 in the browser), 60 moving frames (25 for Erbil and New York without
  symbols), one run each. Times are noisier than counts.
- The branches `overhaul/engine-experiments` and
  `throwaway/picture-experiments` supplied the tools. Views were added for
  Paris, New York and Erbil. MapLibre GL JS was 6.23.1, in headless Chromium with draw calls
  turned off for times.
- Not checked: any real GPU, phone, Mac or Windows machine; frame rates; the
  globe's figures; the picture comparison with MapLibre view by view; the
  sizes of apps; the Flutter issues the engine review links; and the views of
  other packages' users, which rest on the package review.
