# The default look

Branch `overhaul/2a-look`, at 94ee787, on top of `overhaul/round-2` (4625c87).
The pictures but `hills-budget.jpg` are of 6be489d. Every picture is vmap at 1280
by 800 points, the same view before (main) and after, with the built in styles
unless its title says otherwise. "Measured" is on a software GPU: counts and
memory carry over to a device, times do not.

| Picture | Shows |
| --- | --- |
| [low-houses.jpg](low-houses.jpg) | Erbil and Bruges |
| [new-york.jpg](new-york.jpg) | New York by day |
| [night.jpg](night.jpg) | New York and Paris at night |
| [hills.jpg](hills.jpg) | Zermatt, without and with the hills setting |
| [hills-budget.jpg](hills-budget.jpg) | The hills before and after their budget |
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

## A budget for the hills

Zermatt, zoom 13.2, pitch 68, light, measured. The budget goes with the screen:

- a moving frame draws at most one triangle for every ten pixels. Triangles much
  smaller than that cost a GPU work and show nothing more.
- the ground's texture has three pixels for each of the screen's, 32 MB at
  least, and is made once. With two, far roads broke into beads.

| | 2560 by 1600, before | after | budget | 1080 by 2400, before | after | budget |
| --- | --- | --- | --- | --- | --- | --- |
| Indices, moving, million | 4.32 | 0.98 | 1.23 | 2.83 | 0.64 | 0.78 |
| Indices, still, million | 2.43 | 0.63 | | 1.22 | 0.31 | |
| Ground's texture, MB | 64 | 48 | 48 | 64 | 32 | 32 |
| Textures made while loading, MB | 546 | 314 | | 336 | 202 | |

- Of the 546 MB, 320 were the ground's texture and its depth, made four times as
  it grew. About 209 are the frame's own, hills or not, and are not changed here.
- Half of what the ground's texture counts is its depth, which is in tile memory
  where the device has it (read from the storage mode, not measured on one).
- A built in style's ground has no finer grid than its heights, or than eight
  pixels a cell. A style that an app brings keeps its 128 cells and its larger
  texture; flat colours and pictures laid into it are two triangles for it too.
- The far ground differs a little from before: 0.7% of the pixels by more than 16
  of 255 in a trial at the same settings.
- What the numbers mean in milliseconds needs a real GPU.

## The shadows' textures

- They are let go at once on the globe and under a style without the look.
- On a flat map they are let go after 60 frames. A map that stops sooner keeps
  the 38 MB until it draws again, as no frame is drawn only to free them.
- They are drawn again while earlier frames may still read them. That is safe on
  Vulkan as far as Impeller's source shows: the pass waits for earlier fragment
  reads and colour writes on the same queue (read in render_pass_builder_vk.cc,
  not tried on a device).

## Checks

- MapLibre 6.23.1 render suite with `--gpu`: 1,417 of 1,778 in scope, 1,423 of
  1,873 in all. The floor is 1,410. `icon-pixelratio-mismatch/default` is red on
  `overhaul/round-2` alone too. `icon-overlap/always` is red on main when it runs
  alone and wavers in whole runs.
- `flutter test`: one failure, "clearing the cache goes past a folder it cannot
  delete", which fails on main too. The likely cause is that the container runs
  as root.
- The 37 unit tests that need a GPU pass.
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
