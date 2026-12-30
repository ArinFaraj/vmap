# Two faults seen on Android emulators

A tour of the map that plays by itself showed both on emulators with Android's
OpenGL ES. Neither was reported by the map.

## Dark ground without buildings

Ground near the horizon was dark, and the buildings that shade it were missing.

Repeated at 60 frames a second on Linux by comparing, in each frame, the tiles
the light map holds with the tiles whose buildings are drawn. Moving between
four cities it happened 48 times, in 475 frames, 6 times with much of the
buildings gone. An emulator that draws a frame a second shows it for seconds.
Phones can show it too.

As the map zooms out past a whole zoom level it wants coarser tiles far away.
Until they came only a tile coarser still could stand in for their buildings,
not the four finer ones already there. The buildings left at once, and their
shadows stayed until the light map was next made.

- The finer tiles now keep the buildings until the coarser tile comes.
- A square of the light map that holds buildings in view that are not drawn is
  made again before the others and without waiting.

On the same route: once with much of the buildings gone, for 4 frames, before
6 times and 37 frames. In all 439 frames, before 475. What is left are nearly
all slivers at the edges of the screen.

## A map that is no longer drawn

In one of five short tours the first flat picture stayed on the screen while
the map tilted and moved. The log had 74 lines with 0x506, an operation on an
incomplete framebuffer. No other log had one.

What is known: flat frames, drawn with one sample a pixel, came through, and
all that are multisampled did not. The samples and their depth are the only
textures all of these share. They are made once and are renderbuffers in
OpenGL ES, whose storage is allocated late, and Impeller checks a framebuffer
only in debug builds. So one failed allocation would lose every such frame for
good without an error. That it was this allocation is judged from the pictures
and the log. It was not caught in the act.

With OpenGL ES the map now draws one colour through new samples and reads a
pixel of it back. If the colour is not there it makes them again, and after
three tries it draws without multisampling. A flat map makes no samples and
pays nothing. Tested with samples spoiled on purpose, in
`test/frame_passes_gpu_test.dart` and in an app on Linux's OpenGL ES.

## A city without any shade

In 5 of 25 tours New York had no shade at all, on walls or ground, though the
light map was made again and again. It came with making the two squares of the
light map one at a time over two frames, and needs very slow frames:

- The near square was made first. Where a frame takes a second and tiles keep
  coming, it is out of date again each time, so the far one was never made, and
  without both no shade shows. A square that is not there now goes first.
  Once both are there the one made longer ago does: with new tiles in each of
  14 frames the far one was made once before, and now every second time.
- What a half-made square is made with was let go after two seconds. Where the
  next frame took longer, making it began anew each time and never ended. It
  is then made in one frame.

Both were repeated in `test/rising_shadow_gpu_test.dart`, which failed before. That
the first is what the tours showed is judged from their logs.

## Dark ground where distant buildings come

The mend above did not end the dark ground: long tours still showed it near the
horizon, 1 in 2 of them. Repeated on Linux over New York at 2.6 seconds a frame,
dark in one frame and gone in the next.

When a distant tile comes, its buildings fade in with the ground over 200 ms.
Unlike the buildings of near tiles they do not rise, so the light map did not
know that they were not there yet and gave them their full shade at once. In
the first frame of the fade the ground was as dark as under a building, with no
building on it. The light map is made over two frames where frames are fast, so
there the shade came a frame or two later, still before the buildings.

The shade of such tiles now waits for them as that of rising buildings does, and
grows with the square of the fade. The same moment of the same route is clear.
At 60 frames a second the dark ground lay under buildings still coming in, for
the 200 ms of a fade at most.

A smaller dark band was left in 1 of 18 emulator runs after this. One case was
not covered: where buildings stood on a part of a tile's ground before, as
those of one of its four finer tiles, the tile counted as there already and
its shade came at once on the bare part too. Now shade waits unless buildings
stood on all of that ground. The case is repeated in
`test/rising_shadow_gpu_test.dart`. That it is what the emulator showed is
judged: the band itself did not come up on Linux, with or without this.

## Shade of buildings that others replace only in part

Playing the tilt over Erbil on Linux with a check in every frame, of the shade
in the light map against the buildings drawn, showed one more gap. When a tile
goes and others with buildings cover a part of its place, a half or a quarter
in what was seen, the light map took the whole tile as replaced and kept its
shade, until the rest of the tiles came or it was made again for another reason.

A tile's shade now goes when one of its buildings in view stands where none of
the others are. The light map is made as often as before on that route: 15 to
20 times in four tilts, 15 to 18 before. The case is repeated in
`test/rising_shadow_gpu_test.dart`, which failed before.

As a square is made over two frames, and one square after the other, the shade
still went up to three frames after the buildings. At 60 frames a second nobody
sees that. An emulator shows one frame for seconds, and there it was a dark line
where a large building had stood. Where the last frame took over 100 ms, all
squares that hold such buildings are now made at once in the frame they leave.
That was not all of the line the emulators showed.

## Distant buildings cut off at the ground

The line came once more, in 2 of 18 runs, in the first picture alone. It was then
repeated on Linux by keeping the ground tiles of zoom 11 to 13 from arriving: a
long dark line where the citadel of Erbil stands, for as long as they are away.

While a tile is on its way, smaller ones under it that are here stand in for it.
Where a coarser one stands in as well, each is cut to its own square on the screen,
so that no building is drawn twice. Far away in a tilted view that square is a
strip a few pixels high, and walls and roofs rise out of it: of a building
little more is left than where it meets the ground, which has its full shade.
The tiles drawn for their distant buildings alone would have shown them, but
took such a cut tile as one that shows them already.

They no longer do, so the buildings are drawn whole. With the same tiles kept
away the citadel and the town around it stand. The case is in
`test/tile_fade_test.dart`, which failed before. Unlike the other faults here
it does not need slow frames: over a slow network a phone would show it until the
tile comes.
