# Deep checks

The whole engine run hard, to find what reading misses, at 96e27be and then on
the three reviews that followed it, joined. [M] is measured or shown by a test,
[R] read, [J] judged. Linux, software GPUs, Flutter 3.50.4: frame times here say
nothing about a phone.

## Found

1. **The map went on by itself after a turn of the mouse wheel** [M]. An app
   that moved or stopped the map while the wheel's zoom still ran was not
   obeyed, and over hills the camera shifted. Mended;
   `test/wheel_then_app_gpu_test.dart`.
2. **Fog lay over far buildings, now and then** [M]. In a style with a `sky` and
   a layer on the ground after its buildings, as in Liberty, buildings heavy
   enough to be drawn in several passes were fogged and lighter ones were not,
   so that the haze jumped as the map moved. MapLibre never fogs them. Older
   than the reviews. Mended; a case in `test/city_in_parts_gpu_test.dart`.
3. **A whole tile was lost over one line that turns straight back** [M]. Where
   its two directions cancel out but for a rounding error, a corner of the line
   was not a number and the tile was given up. It hit 2 of 6,965 real tiles,
   one over London at zoom 8; with the mend all of them build at every zoom.
   Older than the reviews. Mended; `test/tessellate_test.dart`.
4. **Hills in the browser came to rest later** [M]. First full picture of
   Zermatt in Chrome, middle of five rounds, without and with `vmap_start.js`:

   | | without | with |
   |---|---|---|
   | before raised ground grew into place | 1,059 ms | 1,090 ms |
   | 96e27be | 1,382 to 1,404 ms | 1,743 to 1,780 ms |
   | with heights that blend in faster | 1,229 ms | 1,527 ms |
   | MapLibre | 813 to 846 ms | |

   What is left is most likely the half second over which the ground grows [J].
   It stays: without it, flat ground already on the screen jumps up.

## Run on the joined reviews

| Check | Result |
|---|---|
| MapLibre's render tests | 1,537 of 1,778, floor 1,529 |
| `tool/robust.sh`, 14 kinds, 8 rounds | all pass |
| `tool/vulkan.sh` with validation layers, 8 kinds | pass, nothing new reported |
| `tool/browsers.sh`, all scenes | pass in Chrome, Firefox 162, WebKitGTK 2.52 |
| 32 pictures of four cities, pitch 0 to 84, beside 96e27be | no building missing |
| 21 places in Liberty, Bright and Positron beside MapLibre | alike but for which names show |

One view of the 32 differs on purpose: shadows close to the camera at a pitch of
84 were missing and are there.

On Vulkan `moves` failed once, a map not at rest within 60 seconds, while other
heavy work ran on the machine. Alone it passed.

Run at 96e27be only: the Android emulators (OpenGL ES), the 14 samples of the
example app with every button pressed, and the numbers beside MapLibre, which
are as in [versus-maplibre.md](../../versus-maplibre.md) in six of seven views.

## New checks

- `tool/robust.sh` has six more kinds: layers of an app's own, words, questions
  asked of the map, engines shared by maps, regions kept offline, and all of it
  mixed. After each round it compares the picture with that of a map made
  afresh. Before, a wrong picture passed as long as nothing threw. An error of
  the engine's own that only `onError` was told of is a fault now; that is how
  the lost tile had passed unseen.
- `tool/robust_android.sh` runs the same on a device or an emulator, and
  `.github/workflows/robust.yml` runs both each week with another seed.
- `tool/browsers.sh` has two scenes of trouble after which the first picture has
  to come back.
- `example/integration_test/samples_test.dart` opens each sample and presses all
  it has.
- The render suite notes a map that was still busy when its picture was taken,
  and PATIENCE sets how long it waits. On a slow machine two Positron maps were
  taken without their streets; given time they are right.

## What brought the emulator down

In the first run on Android emulators the emulator itself died twice, and later
in about four of ten tilts to the horizon, always at the same instruction of the code its
software GPU makes of a shader. The constants that shader read were the nine stops
of the sky's gradient: it was Flutter's `linear_gradient_uniform_fill.frag`, a loop over
arrays of 256 colours and 128 pairs of stops. Flutter draws a gradient with it on
OpenGL ES unless the gradient ends exactly at its rectangle's edges; then the
vertices carry the colours. The sky's now does. The tilts were played 80 times on eight
emulators without a crash; before, each of eight fell within the first two
rounds. That the emulator's compiler is at fault and not the shader is judged.

An app's own gradients can meet the same fault there.

## Not checked

- A phone, a Mac's or Windows's own GPU, Safari, and frame times.
- `sleep`, the app sent away and back, may seem to hold more memory over few
  rounds. Runs of it need many rounds before a rise means anything.
