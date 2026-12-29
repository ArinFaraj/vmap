# Late frames after the phone's sixth run

[M] measured, [R] read in the source, [J] judged. Measured in a profile build
on Linux with a software GPU, vmap's own light style, a cold start: New York,
Paris over hills, and Amsterdam in and out, 8 seconds each, about 2,000 frames.
Pauses and the CPU time of a frame compare; nothing here shows what a phone
does.

## What the slow frames spent their time on

A slow paint now names its parts (`draw`, `light`, `begin`, `text` and so on)
and, as `cpu=`, how much of it the thread was running. `lib/src/trace.dart`.

- **Buildings.** Drawing them takes about 0.5 ms. Nearly every frame where it
  took 3 to 7 ms holds a collection of Dart's memory, which stops the map
  whichever isolate made the garbage [M]. It falls into the part that happens to
  be running, and buildings are the longest part [J].
- **Labels.** Mostly real work. On a map that has just come to rest, one frame
  placed labels for 3 ms and then drew text for 4 ms, 8 to 9 ms with the rest
  [M].

## Why so many collections

After a collection of the long-lived memory, Dart starts the next one at the
first idle moment once a single megabyte has been added [R]. Lists over 64 KB
are added there at once [R]. The tile workers made 278 to 924 MB of such lists a
leg, the first load with it, nearly all to work in and throw away [M].

## What changed

- **Tile workers keep their lists.** One store for each worker, at most 32 MB,
  takes in every list a tile is built in, also those its geometry is sent from,
  once the copy is made. It is emptied 2 to 4 seconds after the last tile. In a
  browser geometry is sent without a copy, so there those lists are not reused.
- **Labels at rest share one time.** What placing took comes off the time for
  drawing text, and both are shorter: 3 ms together, not 7.

| the same flight, two runs each | before | after |
|---|---|---|
| collections of the long-lived memory | 171, 172 | 108, 100 |
| time they stopped the map | 382, 353 ms | 252, 254 ms |
| frames over 5 ms | 15, 13 | 9, 14 |
| frames with over 6 ms of labels | 4, 3 | 0, 1 |
| longest part of labels | 9.0, 8.9 ms | 3.6, 6.3 ms |

[M]. The memory of the process at the end of each leg is the same within 4%.
306 tiles built with the old and the new code are equal to the byte, with each
list given back filled with junk first.

## Not better, not known

- One pause is as long as before: 2 ms, up to 8.
- About a hundred collections are left. What starts them now is mostly the
  tiles that stay and their buffers on the GPU, not lists thrown away [J].
- With labels at rest limited to 3 ms a frame, a map settles over a few more
  frames.
- 16 MB for each worker was not enough for Paris: 57 to 60 collections in that
  leg, 40 to 46 with 32 MB, 70 to 77 before.
- Whether fewer frames are late on a phone, only a phone shows.

## Memory in the hard-use run "moves"

It passed its 60 MB limit by 32 MB once. Played for 40 rounds, old and new code
side by side, memory climbs with both [M]:

| | MB a round | mean |
|---|---|---|
| before this change | +3.4, +3.7 | 652, 619 MB |
| with it | +2.5, +5.2, and +4.5 played alone | 592, 691, 634 MB |

- The spread between runs is as large as any difference, so this change is not
  shown to add to it, nor quite cleared.
- Dart's own memory is level at 121 to 125 MB in all five. What climbs is outside
  it. A later profile puts it in the software GPU's driver: memory-at-rest.md.
- memory-at-rest.md called moves level after one run of the same code. That was
  too early.
