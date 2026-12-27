# What an app carries and a page downloads

What vmap adds to a download, what was cut, and what was looked at and left.
Done on 2026-12-27 on Linux with a software GPU, Flutter 3.50.4 unless named.
[M] was measured, [R] read in the source, [J] judged.

## Result

Bytes, with the sky's shaders in the bundle; compressed with gzip [M].

| | Before | Now |
| --- | --- | --- |
| Shaders in a web page | 1,053,544 (151,852 compressed) | 212,256 (40,094) |
| Shaders on iOS and macOS | 1,053,544 (150,837) | 437,552 (44,785) |
| Shaders on Android, Linux and Windows | 1,053,544 (150,837) | 449,056 (115,273) |
| Fonts a page loads, no name needing them | 308,736 (171,784) | none |

A page of a flat Zurich loads 282 KB less, compressed, one of Erbil 110 KB less.
The first full picture in Chrome, median of seven loads, each answer after 40 ms
and all of them sharing a line, `vmap_start.js` in use [M]:

| | Before | Now |
| --- | --- | --- |
| Zurich, 20 Mbit/s | 4,063 ms | 3,937 ms |
| Erbil, 20 Mbit/s | 4,933 ms | 4,957 ms |
| Zurich, no limit | 1,383 ms | 1,359 ms |
| Erbil, no limit | 2,019 ms | 2,059 ms |

The runs of one row are up to 300 ms apart, so only the first row is a
difference. The two rows with no limit were measured against a bundle of
1,141,736 bytes. The pictures of both places are the same before and after.

## What was done

1. **Each platform gets the shaders it can draw with.** The compiler writes each
   shader for Metal on iOS, Metal on macOS, OpenGL ES, desktop OpenGL and
   Vulkan. Flutter GPU never reads the desktop OpenGL one [R:
   lib/gpu/shader_library.cc]. The build hook copies the compiler's file into
   three, and the `platforms` of an asset in `pubspec.yaml`, which Flutter has
   on 3.47.1 too, gives each platform one. The rest of the file is as the
   compiler wrote it, which a test compares. A bundle in a format vmap does not
   know is copied whole, so a new Flutter gets a larger file and not a broken
   one. Formats 2 (3.47.1 and 3.50) and 3 (3.52 beta) are known.
2. **vmap's own fonts wait for the first name that needs them.** A style with
   glyph ranges writes nearly every name with those. The fonts are for letters
   Unicode gives no joined forms, such as the Kurdish ones, for fonts the server
   lacks and for names without a font. They are still loaded at the start when
   the app gives fonts of its own or asks for `VmapGlyphs.fonts`. This holds on
   every platform. A name that needs them waits for them as it waits for its
   glyph range, and no other name is drawn again.
3. **`tool/check_fixes.dart`** runs `dart fix` over code written for 0.31, and
   compares and compiles the result. It fails on the fault the review found.

## Looked at and left

- **A bundle of their own for routes and moving things** would now save a page
  6 KB compressed, and add a second file to load and to lose [M].
- **The code.** The compiled Dart of vmap in a Linux app is 2.57 MB, from 2.08 in
  0.31.2, spread over more than 150 files. The largest growths are the default
  styles (38 KB), label placement (29), light and shadows (29) and road signs
  (28), each a feature. Nothing large is there without a use [M].
- **Tile building in the page's own code.** The page holds what the worker holds,
  for browsers where the worker does not start. WebAssembly builds do not split
  code, so it cannot be left for later [J].
- **Glyph names in the font files** are 17 KB, 8 KB compressed. Taking them out
  means shipping changed fonts [M].
- **The bundle of `vmap_scene`** could be 9 KB compressed smaller. It is its own
  package, and the models an app draws with it weigh far more [M, J].

## Checked

- Unit tests and GPU tests on 3.47.1 and stable. On 3.52 beta the GPU tests of
  moving things failed before and after, since they read a picture before the
  GPU was done; they wait now, and pass.
- MapLibre's render tests: 1,438 of 1,778.
- Release builds for Linux and the web on 3.47.1, stable and beta.
- The example draws a map in CI with the cut files: on Linux and Windows on
  3.47.1, stable and beta, on macOS on 3.47.1 and stable, on iOS on 3.47.1 and
  beta, on Android on stable and beta.

Not checked: real devices, Safari and Firefox with this change.
