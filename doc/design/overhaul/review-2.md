# The phone fixes and the work before them

A second review: everything joined after [review.md](review.md), up to
`cdae537`. The parts that matter on a phone came first, as a test on one had
failed ([phone-gpu.md](phone-gpu.md)). Done on 2026-12-27 on Linux with a
software GPU, on Vulkan where it says so. [M] was measured, [R] read in the
source, [J] judged. Nothing here was run on a phone. Each list is ranked by
what it does to an app.

## Faults, fixed

1. **A tilt over a dense city still passed what an Arm GPU keeps for a pass.**
   While buildings come in they were drawn twice in one pass, solid once for
   depth and once to show. Where twice is more than the limit they are now
   drawn once. A building layer the style itself makes see-through was always
   drawn twice, and is drawn once there too [M: the most vertices of one pass
   hand on, in MB, on Vulkan at 1080x2400, tilting, turning and flat again at
   three zooms].

   | | Before | Now |
   | --- | --- | --- |
   | Paris | 263 | 132 |
   | Midtown New York | 156 | 100 or less |
   | Erbil | 141 | 100 or less |
   | Downtown New York | 140 | 100 or less |

   Arm's region is 180 MB and vmap aims at 96. With hills on the most is now
   126 MB, with the Liberty style 101 MB. It is a likely cause of refused
   frames while tilting [J]. Buildings that share their depth with an app's own
   layers cannot fade in as a picture of their own, and drawn once they pop up
   in one frame [M: `tilt_gpu_test.dart`]. They are drawn twice up to 160 MB,
   so there only a city like Paris pops. A browser draws them twice always, as
   before.
2. **A layer of the app the GPU refused something was gone for good.** One
   buffer or texture refused, and the models, the route or the fleet it was
   for never came back, though the map went on. Such a layer is let go of and
   loaded again after 1 s, then after twice as long each time, five times. Its
   failure is reported once [M: `custom_layer_gpu_test.dart`].
3. **Letters were read from the wrong places after a refusal.** The atlas of
   letters forgot where they were before it had its larger texture. If that
   was refused, every name on the map was broken from then on. It keeps the
   old texture and its places now, and asks again. This would look like
   rendering that breaks on zooming in; whether it is what a phone showed is
   not known [R, and M: `refused_textures_gpu_test.dart`].
4. **Icons, patterns, dashes and gradients stayed missing** after their texture
   was refused once. They are asked for again [M, the same test].
5. **A refused buffer for names made every later frame fail,** up to the
   canvas: it was noted as made before it was [R].
6. **A picture that could not be read was asked for again every frame.** It
   waits a second now [R].

## Left, not fixed

- **Buildings drawn once are not split further,** so Paris is still over the 96
  MB aimed at, though under Arm's 180 [M].
- **Models are not counted** in what a pass may hold. 300 walking people of 750
  vertices are about 23 MB, but nothing stops an app from showing a thousand
  detailed models, and there are no simpler ones for far away [R].
- **A GPU once found slow stays so** until the map is made again: tiles never
  fade again after a second refusal or two slow stretches [R].
- **Ground is missing where a height source has deep tiles without the coarser
  ones above them** [R, known before].
- A picture source at an angle, on hills or the globe, is not tried again when
  Flutter fails to draw it upright once [R].
- A height tile that arrives sends up to nine textures again [R].

## Read, and no fault found

Frames in flight and the recovery, the light and shadow maps, raised ground
and its texture, height tiles, reading of pictures, screen reader and keyboard
support, gestures, markers, location, the cutting of tiles, drawings that share
their triangles, the canvas's buildings, fog and air, the page's own frames and
the first picture.

Not read to the end: colour spaces in `color.dart`, letters drawn with the
device's fonts, the reading of glTF files, and the tools.

## Checks

- Unit tests pass but one, which fails only when run as root. The GPU tests of
  both packages pass, one of `vmap_scene`'s being skipped.
- `tool/vulkan.sh` passes. With checks of synchronization on, over hills, only
  the kinds of reports listed as Flutter's own came.
- MapLibre's suite: 1,536 of 1,778, floor 1,529.
- `tool/robust.sh`: pages, sizes, sleep and tiles pass. Jumps and fingers were
  not run again.
- The browsers were not run again. What changed in the pictures and layers is
  shared code, so a run of `tool/browsers.sh` after the join is due.
