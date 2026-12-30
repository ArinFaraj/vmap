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
