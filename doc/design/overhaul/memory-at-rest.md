# Memory given back at rest

[M] is measured, [R] read in the source, [J] judged. Linux, a software GPU, a
profile build.

## Why

`tool/robust.sh fingers` now and then ends over its limit of 60 MB: what the
second half of its 12 rounds adds, by one reading in the middle and one at the
end. The question was whether the map holds on to something.

## Result

- **Moving the map with fingers leaves nothing behind** [M]. Without the
  comparison of pictures, 49 rounds change the process by -0.06 MB a round,
  give or take 0.28.
- **The readings swung**, up to 160 MB from one round to the next at one and the
  same view, so two of them say little. Two things in vmap made a good part of
  it, and both are mended. What Dart holds, textures and buffers with it, was
  120 to 261 MB at a reading and is 110 to 150 [M].
- **vmap holds on to nothing more, but for the letters of a style's fonts**
  [M]. With both mended, rounds measured one after another at one view:

  | run | rounds | process, MB a round | mean |
  | --- | --- | --- | --- |
  | fingers, no pictures compared (before the mends) | 49 | -0.06 +- 0.28 | |
  | moves | 40 | +0.15 +- 0.40 | 587 MB |
  | moves, before the mends | 40 | -0.03 +- 0.54 | 628 MB |
  | maps opened and closed, ten a round | 30 | level, 505 MB first and 521 last | |
  | the picture read back, 40 times a round | 40 | level, 505 MB first and 502 last | |
  | fingers with pictures compared | 110 | +0.84 +- 0.11, see below | 677 MB |
  | an app's layers | 40 | +2.45 +- 0.57, see below | 603 MB |

- An app's layers climb, in five runs of five. A profile taken at the very
  moments the test reads shows the memory asked for at +1.24 +- 0.75 MB a round
  over 32 rounds, and buffers, shaders and textures level within their scatter,
  while the C library calls 4.35 +- 0.53 more a round in use and keeps another
  4.6 that is free. So most of the climb is what the library loses between
  pieces [J], not what is held.
- Dart's own objects grow by 0.33 MB a round there. Those are the **letters of the
  style's fonts**: each part of the world brings new scripts, and a range of 256
  letters once fetched stays as long as the map, 30,000 letters and 13 MB after 40
  rounds of places all over the world. The fonts' size is the end of it. Left as
  it is: labels look letters up at any time.
- The run of 110 rounds is flat but for one step: means of ten rounds are 629 to
  663 MB for the first 60 and 701 to 717 for the last 50. **Who holds that step
  was not found**: it was not profiled that far. Of the whole rise, what Dart
  holds makes up 0.07 MB a round.
- A profile of the heap over 30 rounds of the views the comparison visits: what is
  in use changes by +0.33 +- 0.32 MB a round. Shaders (244 MB) and textures (82)
  stay as they are. What swings are the tiles' shapes, 46 to 74 MB and the same
  again in the driver, as OpenGL ES in Impeller keeps a copy of each buffer, and
  3 to 24 MB of the software GPU's lists of triangles.
- The limit of the test stays as it is, and it still gives false alarms: with the
  mends sleep, fingers, styles and jumps pass, and pages (136 MB), moves (62) and
  layers (67) go over 60. Pages and moves are level in the longer runs above, but moves was not in five later ones: see late-frames.md. A run that fails is best repeated
  with `ROUNDS=40 COMPARE=off`, where a leak shows as a line that keeps going up.

## What was held

- **Room of tiles let go** [M]. Asked to give memory back, the map lets go of the
  tiles out of view, but their buffers waited for the GPU to finish, and were
  looked at again only in a later frame or by a timer seconds after. A view
  that needs 29 MB held 36 to 104. They now go as soon as the GPU says it is
  done, and Dart is made to collect them: 36 to 57 MB. This is what an app is
  asked for when a phone runs short of memory.
- **The last hills** [M]. With hills switched off, the map kept the last raised
  ground, all its tiles of heights and their textures, for as long as it lived:
  5 to 9 MB of textures here, and as much again in Dart.
- **The picture laid over hills or the globe** [M]. It was let go after 60 frames
  without it. A map at rest draws none, so it stayed, up to 48 MB here. It now
  goes after a second, or at once when memory is asked back.

## Changing styles over and over

`tool/robust.sh styles` climbed by about 2 MB a round. It changes four things and
moves the map; with one kind of change and the map standing still, the causes
show. The memory was read as the C library, the kernel and Dart count it, and
Dart's objects were counted by class in an early and a late round and followed
to what holds them [M].

| 20 to 35 rounds, the map still | process, MB a round | Dart, MB a round |
| --- | --- | --- |
| day and night, before | +7.86 +- 0.87 | +1.47 +- 0.01 |
| day and night, now | +0.42 +- 0.52 | 0.00 +- 0.00 |
| all kinds of change, before | +4.70 +- 0.49 | +0.62 +- 0.02 |
| all kinds of change, now | -1.30 +- 0.85 | see below |

What was held:

- **The text layers of every style shown** [M]. The size of a layer's text is
  remembered for the zoom it was read at, and those were let go when the zoom
  changed only. A map that stands still while its style changes kept each style's
  layers, with all their expressions.
- **The letters of every style with fonts of its own** [M]. The worker that draws
  letters, and the list it is started again from, kept all they were given.
- **A texture for every ground colour drawn over hills or the globe** [M]. A colour
  that fades, or follows the zoom, is another one in each frame. At most 16 are
  kept now.

**Found on the way: letters of the wrong font** [M]. Fonts are numbered from the
same number in each style, and the renderer's atlas of letters, as well as the
pages the canvas draws from, looks letters up by that number. After a change
between two styles whose first fonts differ, letters drawn before kept the old
font's shape in the new style's place. A test shows it without the change. The
atlas and the pages now start over when the style's fonts are others.

**With the map moving as well the mends do not show** [M]: moving let go of the
text layers anyway. Over 82 rounds side by side the process climbs by +0.85 +-
0.10 MB a round now and by +0.60 +- 0.09 before; what Dart holds, by 0.13 and 0.30.
Shorter runs contradict each other, from +0.5 to +3.0 over 30 rounds and level
over 43, so nothing under 80 rounds says much.

## What climbs while the map only moves

`tool/robust.sh moves`, which changes no style, climbs by +4.38 +- 0.35 MB a round
over 60 rounds, from about 560 to 800 MB. Dart, and the textures and buffers vmap
holds, stay level [M].

A profile of every allocation over 36 rounds, summed at the moments the test
reads, over the last 31 of them [M]:

| who asked | in use, MB a round | mean |
| --- | --- | --- |
| all | +2.22 +- 0.82 | 588 MB |
| the software GPU driver (libgallium) | +2.39 +- 0.77 | 259 MB |
| Flutter's engine, vmap's buffers with it | -0.17 +- 0.19 | 71 MB |

So the climb is in the driver, and more than half of it in one place that grew
from 10 to 75 MB and kept between 49 and 75 after. The driver came without names
for its functions; that these are its lists of triangles is judged from the
earlier profile. Another driver need not do the same, so this says nothing of a
phone. Not followed further: the profile covers 36 of the 60 rounds.

## Checks of the changes of style

- 920 unit tests, one of which fails only when run as root, all 143 GPU tests and
  the 39 of vmap_scene. New ones cover each thing held and the wrong letters.
- MapLibre's render tests: 1,537 of 1,778, no test other than before.
- `tool/robust.sh styles` with pictures compared, `tool/vulkan.sh` with validation
  layers, and tilted, hills, globe-hills, lost and reopened of
  `tool/browsers.sh` in Chrome.
- Not run: Firefox, WebKit, a Mac, a phone.

## Checks

- All 141 GPU tests, two of them new, and 910 unit tests; one fails only when
  run as root.
- MapLibre's render tests: 1,537 of 1,778, and no test changed. One that goes by
  time, regressions/mapbox-gl-js#6706, failed beside other work and passes
  alone, three times of three.
- `tool/vulkan.sh` with validation layers.
- `tool/robust.sh`: see above. No picture differed and nothing failed but the
  limit on memory.
- Chrome: all scenes of `tool/browsers.sh`.
- Not run: Firefox, WebKit, a Mac, Android, a phone. In a browser the driver frees
  buffers when told, and only the picture's second is new there [R].
