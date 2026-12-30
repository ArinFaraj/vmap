# Frames that wait for a pipeline

[M] measured, [R] read in the source, [J] judged. Measured on Linux with
software GPUs, on Vulkan in the host of `tool/vulkan.sh` and on OpenGL. Counts
compare; times say nothing about a phone.

## What was wrong

A phone showed one paint of 154 ms over New York. Its line was missing from the
list of slow paints, which kept the newest 300 over 5 ms, and it came early [R].

A GPU compiles a pipeline the first time it is drawn with in a new state: number
of samples, blending, depth, stencil, faces left out, triangles or lines.
Flutter GPU does so inside the draw call, and the UI thread waits for it [R]. In
the host such a paint takes long and uses next to no processor time [M].

One map was shown New York tilted, flat, tilted again, turned and from far, the
globe, Paris, and all of it over hills. 24 pipelines were made in the middle of a
movement or after a jump, 12 of them as the city lay down flat [M]. With 15 ms
added to each, that gave paints of 131 and 277 ms [M]. That the phone's 154 ms is
one of these is judged: it fits, but no phone has shown it.

vmap did draw with some pipelines ahead of time. It did ten in one frame, only
for the number of samples in use, and buildings in a state no frame draws them
in [R].

## What changed

- `lib/src/gpu/draws_ahead.dart` lists what a style can draw with and draws
  nothing in each state while the map stands still: until 3 ms have passed, then
  a pause as long as the frame took. A moving map is left alone, unless the last
  one took under 3 ms. While tiles and labels still fade in, only every eighth
  frame does it. In a browser it draws with what it did before.
- A timer asks for those frames. The map does not call itself busy with them, so
  `onIdle` comes as early as before; `stats.compiling` tells of them.
- The same views now make no pipeline outside a rest [M]. `tool/vulkan.sh first`
  plays them, with Vulkan's validation layers on, and fails if one does.
- `slowPaints` keeps the 300 slowest, and names this work as `ahead=`.
- The picture for tiles that fade in and the one shadows are made with stay until
  the map has rested for one and two seconds. They were given back and made again
  within one movement. A phone's paints of 12 to 16 ms in `begin=` fit the making
  of such a picture [J]; in the host the slowest `begin=` was that frame [M].

- Raised ground wears patterns but never asked for their pixels itself: the old
  warm up did so by chance. The first frame asks now.

## What it costs

- A style with buildings and the globe has some 50 states. At 15 ms each, a guess
  for a phone, that is under two seconds of every other frame coming late after
  the first start, while the map rests [J]. Impeller keeps what Vulkan compiled on
  disk [R], so later starts should not see it.
- On OpenGL nothing is kept, and a state took 90 to 200 ms on the software driver
  [M]. The gain is small there: over New York 2 or 3 paints over 50 ms fell into
  movements, not 4, and 4 to 9 more came in the first five seconds, at rest. 3.2
  and 3.5% of all frames were late, not 1.3 [M]. Only the samples in use are drawn
  ahead there: Android's emulator can mix up the sizes of renderbuffers, so these
  go into the frame's own target.
- 10 MB for the fading picture and 8 MB for the shadows' stay while the map moves,
  at 1080 by 2400.

## Not better, not known

- The other late frames of a phone are 8 to 11 ms. An ordinary one takes 4 to 5,
  and a pause of Dart's memory adds the rest [J]. A flight in a profile build still
  has about 90 collections of the long-lived memory in 16 seconds [M].
- Telling Dart an eighth of what GPU buffers weigh does not change that: 85 and 89
  collections, 90 and 96 without [M]. It was left out.
- The first tile of a style that needs wide vertices, routes, moving things and an
  app's own layers still make their pipelines at the first draw [R].
- After a style change what only the new style needs is made as it is drawn [M].
