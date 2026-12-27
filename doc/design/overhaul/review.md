# The whole package before the release

A review of everything since 0.31.2, read and run as an app's author meets it.
Done on 2026-12-26 on Linux with a software GPU: sizes, counts and pictures
compare, times say nothing about a phone. [M] was measured, [R] read in the
source to its end, [J] judged. Each list is ranked by what it does to an app.

## Faults, fixed

1. **`dart fix` left apps that did not build.** It turned `VmapOverlay(...)`
   into `VmapData.json(...)` and left the type `VmapOverlay` on what held it.
   It renames the type too now [M: the demo and the README's code of 0.31.2,
   which build unchanged on this version]. Left by hand: `overlay: maybe`
   with a value that can be null, and `engine.overlay = ...`.
2. **Offline regions lacked letters of the app's own names.** Names a
   `VmapSymbolLayer` writes from typed data (`VmapData.points` and the like)
   were not read when a region chose its glyph ranges, so names in a script
   the tiles do not use could not be drawn without a network [M].
3. **The shaders every app loads had grown 2.7 times.** The bundle went from
   403 KB in 0.31.2 to 1,074 KB, 58 to 178 KB compressed. The compiler writes
   a function out at every call, in five languages, and the map's vertex shader
   called its projection seven times. It calls it four times now: 986 KB, 140
   KB compressed [M].
4. **`reload()` and `clearCache()` kept the old heights** of raised ground [M].
5. **The notices lacked MapLibre GL JS.** Text shaping, the globe and several
   shaders follow its code closely, which its licence asks to be named for [J].
6. **Pages out of date:** the example of `VmapUserLocation` made a new stream in
   every build, against its own advice; the guide's list of built in layers
   lacked six; the roadmap said nothing had drawn on Windows and Linux.

## Tried and taken back

One shader for both vertex layouts, through an attribute with fewer numbers
than the shader reads, would save another 20 KB compressed. On a busy machine
about one picture in 80 then came out slightly different, never with a shader
for each layout (none in 1,800 pictures) [M]. Why is not known. It may be
Impeller or the software driver.

## What the package weighs

Release builds, bytes, before the road signs were joined [M]. "All" is a map
with routes, a fleet, typed data in clusters, the controls and an offline
region.

| | 0.31.2, a map | Now, a map | Now, all |
| --- | --- | --- | --- |
| Linux, compiled Dart | 6,292,440 | 6,833,112 | 7,209,944 |
| Web, `main.dart.wasm`, compressed | 957,599 | 1,030,281 | |
| Web, `vmap_worker.js`, compressed | 203,200 | 226,764 | |
| Shader bundle, compressed | 57,621 | 139,904 | the same |

An app without a map is 2,950,104 bytes of compiled Dart on Linux. What an app
does not use of routes, controls and offline regions is left out of its code
[M]. Not so the shaders: those of routes and moving things, 21 KB compressed,
come with every map. The archive is 2 MB, and the package has no new
dependency.

Points 1 and 3 below are done since, and 2 is not worth it: see
[lighter.md](lighter.md).

## Proposed, not done

1. **Leave out of a web page the shader texts it cannot use.** The bundle holds
   each shader for Vulkan, Metal and OpenGL ES, and a browser reads one of them,
   about a fifth. The compiler has no option for it, so the build hook would
   write a smaller file for the web. Worth around 100 KB compressed before the
   first picture [J].
2. **A bundle of their own for routes and moving things,** loaded with the first
   such layer: 21 KB compressed less for other maps.
3. **Test the fixes of `dart fix`** with golden files in CI. Nothing did, and
   nothing noticed fault 1.
4. **`VmapStyle.copyWith` cannot take `hills` or `languages` away again,** as
   null means unchanged.

## The API against 0.31.2

An app of 0.31.2 builds unchanged, with deprecation notes [M]. A tool that
compares the two finds these changes beside additions [M]:

- `flyTo`, `easeTo` and `fitBounds` return `Future<bool>`: only a class that
  overrides them has to change.
- `network`, `rendering`, `fonts`, `minZoom`, `maxZoom` and `maxPitch`, read from
  a `Vmap` widget, can be null.
- `VmapStyleEdit.applyAll` and `same` are marked internal, and still there.

Two ways of doing one thing remain on purpose: `downloadRegion` beside
`VmapOffline` until the old names go, and `VmapUserLocation`, which follows by
itself so that it survives moves that end `controller.follow`.

## Checked

- MapLibre's render tests, all of them: 1,438 of 1,778, and 1,439 before. The
  one is `regressions/mapbox-gl-js#2769`, which the roadmap lists as passing or
  failing with timing, and it passes by itself [M].
- Unit tests, tests on the GPU, the code of all guides and READMEs, the
  analyzer, `dart pub publish --dry-run`.
- In Chrome lines, dashes, gradients, circles and fills, flat and tilted, before
  and after the shader's change.

Not checked: real devices of any kind, frame times, Safari and Firefox, and
native libraries other than Linux for size.
