# Memory on the GPU

What a map holds on the GPU, by kind, what was let go, and what is left. The
state before is 9c525a0.

Measured with a view of 2560x1600 pixels: in Chrome by counting what WebGL is
asked for (`tool/versus/count_gl.js`), natively on Linux by counting what
Flutter GPU is asked for (`tool/fixed_views.sh`), with a software driver. These
are the sizes asked for. What a driver adds or saves is not in them, and no
phone was measured.

## Result

Built in style, MB, before and now:

| | Textures | Tile buffers at rest | Tile buffers after a move |
| --- | --- | --- | --- |
| New York, tilted, Chrome | 109 to 79 | 56 to 46 | 80 to 60 |
| Erbil, tilted, Chrome | 109 to 79 | | |
| New York, tilted, Linux | | 64 to 52 | 95 to 73 |

Liberty:

| | Textures | Tile buffers at rest | Tile buffers after a move |
| --- | --- | --- | --- |
| New York, tilted, Chrome | 69, the same | 58 to 52 | 74 to 64 |
| Paris, flat, Chrome | 69, the same | 56 to 52 | 81 to 69 |
| Zermatt, hills, Chrome | 156 to 143 | | |
| New York, tilted, Linux | | 64 to 60 | 85 to 81 |
| Paris, flat, Linux | | 61, the same | 121 to 88 |

- What tiles are in memory after a move depends on when each came, so the last
  column varies by up to a tenth from run to run.
- On a desktop a map that was tilted and is flat again holds 131 MB less.
- Pictures of eight views in Chrome are the same but for the shade of single
  pixels of walls, 0.125% of them in New York and fewer elsewhere. The render
  suite passes 1,439 of 1,778 as before.
- In Chrome the processor time of a moving frame is within the spread between
  runs of the old build.

## What was let go

- **The light map of the buildings, 38 to 8 MB.** The heights of buildings seen
  from the sun and from above were two channels of one map of 2048x2048, and its
  depth was kept beside it. They are two maps of half the size, drawn one after
  the other with one depth. The second map is needed only while the light is
  softened, and goes 2 seconds after the last tile with buildings came. So does
  the depth on the web.
- **The ground's texture on hills, by a page for every 4 tiles.** The texture
  that flat layers are drawn into grew by doubling, with a stencil as large.
  It is pages of 4096x1024 now, which share one stencil and go when empty.
  Built in styles hold the ground to three texels a screen pixel at most.
  An app's style keeps the ground as sharp as it was: the same limit made its
  roads softer, twice as far from MapLibre's picture.
- **Four samples a pixel, 131 MB, on desktops.** Tilted maps, hills and globes
  are drawn with four samples, flat maps with one. The samples stayed for good
  once made. A desktop lets them go 3 seconds after the last frame that needed
  them. On phones and Apple silicon they are asked for as memory that lives
  within a pass alone, so nothing is let go there.
- **A road and its casing are held once.** Each layer had a copy of its
  geometry, as a vertex names the slot its paint is in. Now a second layer over
  the same shapes is a second draw of the same indices, with a slot table that
  has its own paint in the same places. Layers whose filters differ in words
  and pick the same features count as the same. It costs up to two draws a
  tile, so it is done from 128 KB on; less is copied as before. In dense cities
  it also brings many tiles under 65,536 vertices, where an index takes two
  bytes and not four.

## What the last one costs

Two native builds that differ in nothing else, a copy each and one held twice,
taking turns, three runs each of 480 frames, the middle one:

| View and style | UI thread, ms a frame | Tile buffers with their slack, MB | Process, MB |
| --- | --- | --- | --- |
| New York, tilted, built in | 0.94 to 0.94 | 25 to 29 | 648 to 641 |
| Paris, moved, built in | 0.92 to 0.88 | 81 to 81 | 776 to 761 |
| Paris, flat, built in | 0.95 to 0.96 | 134 to 113 | 740 to 697 |
| New York, tilted, Liberty | 1.02 to 1.05 | 29 to 29 | 619 to 615 |
| Paris, moved, Liberty | 0.91 to 0.98 | 65 to 73 | 722 to 718 |
| Paris, flat, Liberty | 1.06 to 1.11 | 168 to 156 | 834 to 805 |

- The built in style's frames cost the same. Liberty's middle runs are 0.03 to
  0.07 ms longer, most of it within the spread of the runs (up to 0.09 ms).
- Collections of short lived objects took up to 1.4 times as long over the
  whole move in the built in style, as there are more draws to free.
- Native apps take buffers for tiles in blocks of 4 MB, and two rows needed one
  or two blocks more for fewer bytes. Tiles that were too big for a block and
  had buffers of their own size now share blocks, which is the likely cause,
  not traced.

## A fault found on the way

In a browser the ground of two tiles showed another tile's picture for one
frame, once in 28 plays of a dive into New York. A pass is recorded and issued
when the next begins, and letting go of targets in between deleted every
framebuffer, the one it was to draw into among them. The light map is let go in
mid frame 60 frames after the last building, which came right after the ground
was drawn. The code is older than this work. Made to happen in every frame, it
changed 30% of the picture, and none that can be seen with the pass issued
first, as it is now. No test holds it: those that draw run natively.

## What is left

- **Two canvases on the web, 66 MB of the 69.** One is the map's, as large as
  MapLibre's. The other is Flutter's own, which every Flutter page has.
- **Coarse tiles in New York, 14 MB.** They are asked for first, so a fast move
  never shows bare ground. Kept on purpose.
- **Outlines of buildings in Liberty.** A fill with an outline of another colour
  has it as lines with triangles of their own, 2 MB in each tile of Manhattan
  at zoom 13, which a tilted map holds in the distance and never shows there.
  They could be drawn through the fill's vertices, as outlines of the fill's
  own colour are. About 10 MB, judged.
- **Four byte indices in the largest tiles.** Drawing them in pieces would halve
  them, for more draws. About 5 MB in New York, judged.
- **33 MB while New York moves on the web.** The picture that arriving tiles fade
  from, and its depth. Gone a second after.
- **16 MB in some page loads.** Until Flutter's canvas has caught up with the
  page, frames go through it, and it sometimes keeps the last one. Showing
  nothing until then would avoid it, and the map would come later.

## On a phone's screen

1080x2400 on Vulkan, eleven scenes one after another, 30 seconds each, counted
by the host of `tool/vulkan.sh` (`MEMORY=on`; `DRAW=off` leaves the drawing out,
for a pace nearer a real GPU's, 25 frames a second here). MB, before and now:

| At the end of | Tile buffers | All that is asked for |
| --- | --- | --- |
| New York, tilted | 200 to 180 | 460 to 431 |
| A dive to Erbil | 194 to 123 | 420 to 365 |
| Hills | 198 to 131 | 454 to 414 |
| Names in Paris | 202 to 126 | 450 to 387 |
| Moving things in Paris | 213 to 129 | 449 to 392 |
| Models in a street | 213 to 125 | 433 to 372 |
| The globe, last | 194 to 94 | 416 to 321 |

The last column has 170 MB of samples and depth that live within a pass, 80 of
them Flutter's. What fades at that moment moves it by up to 60 MB.

- **Blocks of tile buffers were never given back.** They stayed at the most ever
  needed, with 48 to 107 MB of 190 in use. A block that is empty for two seconds
  goes now, new tiles go into the fullest block so that others empty, and tiles
  out of view that keep a mostly empty block go too.
- **Phones keep less out of view.** Past 96 MB the tiles seen longest ago go
  until 80 are left, and any after 3,600 frames out of view. It was 192 and 128.
  They are built again from the disk cache.
- **Panning away and back does not show it.** Over New York, tilted, out and
  back after three seconds: no hole and no coarser tile on the way back, with
  the old limits and with tighter ones. After six places in turn, twice, on the
  way back: no hole, and one coarser tile for 5 frames of about 50 in one of two
  runs or more, with the old limits too. With 80 and 56 MB one more tile was
  coarser, so the limits are higher than that.
- **A vertex of the flat map hands on 25 numbers, not 33.** Phone GPUs keep them
  for a whole pass. Kinds that never meet share a place. The estimate behind the
  limit of a pass follows: 116 bytes, not 148.

**After the map is closed** everything it held stayed, in a release build.
Flutter GPU frees a texture or a buffer with its Dart object, and does not tell
Dart how much memory that is. An app at rest allocates nothing, so Dart had no
reason to collect. Measured on Linux in release, after the eleven scenes: 199 MB
of textures and buffers, all still there 30 seconds after the map was gone. So
were 167 to 187 MB in three runs of the last three scenes; in two runs of New
York alone all was freed within a second. A debug build collects more often and hid this: an earlier
version of this text, from one, said that nothing stays.

- Each larger texture and buffer now tells Dart its size
  (`gpu_shim/impeller/weight.dart`). While the map moves, blocks let go are
  collected sooner; at rest it changes nothing.
- A closed map makes garbage in steps of 4 MB, 50 ms apart, until Dart has
  collected what it drew into. 194 MB went to 0 within a second, in 16 steps
  of at most 2.4 ms.
- `gpuHeld` counts the bytes Dart has not collected, and `gpuHeldInPasses` those
  of samples and depth. After the scenes: 123 and 89 MB.

What Flutter keeps for its commands is small. Counted over the eleven scenes on
software Vulkan: 20 command pools that together once held 2,063 draws, and 17
descriptor pools, none given back. Most indices in one pass: 3.9 million.

What a phone adds, judged from two runs on an Arm GPU with Vulkan:

- An app just started, with its first map, reported 107 MB for graphics. The
  screen's own images and Flutter's samples would alone be over 107 if samples
  took memory, so those within a pass seem to take none.
- The rest over what is counted here is then what the driver keeps, most likely
  the vertices of its largest passes. That it keeps this at the most it ever
  needed is judged, no source was found.
- A third run, with the room for tiles cut: 50 MB before the first map, 552 over
  New York, 466 at the end, 435 five seconds after the map was gone. By the
  counts here the map held some 120 of those 435, or 210 if samples and depth
  take memory. The rest, over 170 MB more than before the first map, is
  Flutter's or the driver's.
- The same tour reported 397 MB after the first scene, up to 632, and 551 at the
  end. By the counts here 30 to 100 of that should go, and
  what fewer numbers in a vertex save in the driver.

## An app left and opened again

An Android app can be left and opened again while the system keeps its process.
Flutter then ends and starts anew within it. Measured by ending the engine and
running it again in one process on software Vulkan, New York on screen: 269 MB
stayed after the first end, 539 after the second, 813 after the third. A Flutter
app without a map left nothing.

The tile workers did it. Dart ends the main isolate alone, and an isolate it
started lives on, in the same heap. So nothing in that heap was collected, the
map's textures and buffers with it. A worker now ends with the isolate that
started it: 0 MB after each of three ends.

On Android emulators, which draw with OpenGL ES, 240 MB stayed each time before and
25 to 45 after. Android's heap profiler names the rest: copies of vertex buffers
the emulator's own OpenGL library keeps once the context has ended, 136 of 162 MB
after four ends, and other blocks of the same library. Without a map 40 MB stayed.
Whether a phone's OpenGL driver frees them is not checked. On Vulkan nothing stays.

Looking for it on Linux with OpenGL ES showed another fault: 48, 96, 152, 192 and
240 MB after five ends while the map moved, in the 4 MB blocks vmap's buffers are
made of, and nothing without a map. Impeller queues OpenGL commands and runs them
where its context is current (read in `reactor_gles.cc`). Once the screen is gone
they wait. A waiting command holds its buffers, and those hold the queue, so an
engine that ends first frees neither. Flutter starts one more frame after an app is
left, and a moving map drew it, 6 command buffers here. On OpenGL ES the map now
shows its last frame again instead, and draws once the app is back: 0 command
buffers after the app is left. An engine ended right after leaving, without a
pause, kept 0, 56 and 56 MB after three ends, against 48, 108 and 148. What was
already on its way still stays.

## A fourth run on a phone

The same phone, 266 MB for graphics before the first map, 831 at most and 371
from 8 to 30 seconds after the map was gone, with nothing held by vmap.

- **The start was likely the leak above.** The process was 205 seconds old when
  the app opened. A tour held 211 MB at its end, samples and depth with it, and
  an app just started had 50. Together 261. Judged: without it this run would
  have had about 615 at most and 160 at the end.
- **Samples and depth do take memory there** (wrong, see the fifth run), against what is said above. Judged
  from four sums that come out only with them: that start; 44 MB more with the
  first flat map, which held 30 and 9 in passes; 442 MB after the first scene,
  with 82 and 96; and 88 MB for one image of 10 with 79 of samples and depth.
  Flutter's own, 80 MB, do not show in the 50 of an app just started. Why is not
  known: they are asked for in the same way in the engine's source.
- **Freed memory leaves the figure late**, after 4 seconds and before 8. Readings
  at 5 seconds, in this run and the one before, were too early.
- **Nothing grows with use.** Four tours in one process, counted here: 96, 98, 93
  and 101 MB asked for after each, and the same 118 pipelines, 27 command pools
  and 21 descriptor pools from the third on.
- What is left is the driver's or Flutter's: about 110 MB at rest and up to 275
  in a dense city, over the 50 of an app just started. It is highest where the
  most vertices are drawn in a pass, 3.9 million indices in Paris.

A phone now lets go of the samples and depth of a multisampled frame too, 80 MB,
once the map has been flat for 20 seconds. It was desktops only.

## A fifth run, and minutes of moving

The same phone with the leak mended: 44 MB for graphics before the first map and
109 after it was gone, from 371.

**Samples and depth take no memory there after all.** Read on that phone, before
the first map and after: 11 MB more for one image of 9 MB with 79 of samples and
depth. The judgement from the fourth run was wrong. What it put down to them has
no other explanation yet.

**Five minutes without a rest climbed**: 388, 708, 796, 893, 947 and 881 MB,
minute by minute, and 361 after a rest. vmap held 166 to 323 of it. The rest was
424, 473, 705, 654 and 701, so it rose for three minutes and then stayed.

The same five minutes here, every Vulkan call counted:

- Flutter and vmap together ask for 340 to 540 MB, up and down with each city.
  It does not climb.
- Little is made and freed, at most 213 MB in 20 seconds. With all that was freed
  in the last 8 seconds still counted, the most is 550. Using textures and
  buffers again would not have helped.
- Command pools, descriptor pools and pipelines stay at 17, 17 and 103.

So the climb is in what the driver keeps. **Judged then, and not borne out by the sixth
run: its room for the vertices of a pass.** A GPU that draws in tiles stores what each vertex hands on until the
pixels are drawn. In Linux's open driver for Arm GPUs that room grows by chunks
when a pass needs more, up to a limit, and is not given back while it is used
(read in `panthor_heap.c`, Linux 6.17). The phone has Arm's own driver, whose
source was not read. The long run is the step that needs most for longest: a
median of 119 MB a frame here, where New York by day needs 47 and a globe 7.

It should level off, as the room follows the largest frames and not their
number, and the last three minutes above agree. Not proven.

**What a frame needs is now about 40% less.** Most of it was flat ground, where
each vertex handed on 116 bytes for dashes, patterns, gradients and hills it
mostly did not have. Plain fills and lines on a flat map now have a shader of
their own with 56 bytes, and a building's walls hand on 72, from 80. Measured
over the same two minutes, shadows not counted, in MB a frame:

| | median before | after | most before | after |
| --- | --- | --- | --- | --- |
| New York | 107 | 66 | 158 | 93 |
| Paris | 78 | 48 | | 62 |
| Tokyo | 138 | 81 | 209 | 121 |
| Flying between them | 46 | 22 | 252 | 116 |

This costs some 10 more draws a frame (91 to 107 over New York, from 71 to 97),
and no processor time that shows in runs taken in turns. The globe, hills and browsers
draw as before.

MapLibre's render tests are too small to use the new shader. Run once with it
forced on for every plain layer: no test changes its result. With the shader broken
on purpose, 154 of 290 fail, so they do draw with it.

Shadows still need up to 38 MB in the single frames that draw a whole map of
them again.

## A sixth run: what the driver keeps

The same phone with the change above: at most 857 MB for graphics in the long run,
from 947. Beside what vmap holds, minute by minute: 483, 544, 553, 532 and 659 MB,
from 222 at its start. After 30 seconds of light moving 607, after 10 at rest 567.
With the map gone 449 after 10 seconds and 84 after 30.

**The explanation above does not hold.** The short tour was played here again, 60
frames a second on software Vulkan with a stand-in for the GPU that only takes
time, and every step's work counted. The most vertex indices waiting for the GPU
at once, beside what the phone reported at the end of each step:

| | indices, millions | beside vmap on the phone, MB |
| --- | --- | --- |
| Tilt | 6.1 | 73 |
| New York by day | 11.5 | 101 |
| A city over hills | 11.5 | 246 |
| A thousand moving things | 14.5 | 248 |
| Globe | 1.6 | 236 |
| Long run, first 30 seconds | 11.7 | 483 after a minute |

New York needs as much room for its shapes as the long run and kept 28 MB more than
a light step. So that room alone is not what grows.

**It is not asked for by vmap or Flutter either.** Counted each second over the long
run: all images and buffers in Vulkan are what vmap counts, 83 MB of Flutter's own
samples and depth, and 7 to 8 MB. Blocks hold 4 MB more than what lies in them. The
most was 534 MB over 200 seconds, with no climb. Command pools stay at 9 and
descriptor pools at 9. A debug build, so Dart may collect at other times than in a
release build.

**One fault of vmap's was in it, now mended.** A timer started while a frame was drawn
kept that whole frame: its passes, and with them its images, samples and depth.
Frames shown kept their passes too, and these the images a second pass had read,
after vmap had let go of them. Such images are not in what vmap counts. The most
seen was 97 MB, in the last step of the tour, 20 in a shorter one, and 0 after. On the
phone up to 80 of the 97, the samples and depth, may take nothing.

What is left, some 300 to 400 MB, is the driver's, and which use of it makes it keep
that much is not known. That it falls between 10 and 30 seconds after the last
drawing, and that no reading was taken later than 10 seconds with a map open, leaves
it open whether a map at rest gives it back.

## A seventh run: tilted cities while moving

The same phone, Android 17 on Vulkan, with the change above. The long run came in
four parts, each followed by 40 seconds of a map standing still. Graphics memory beside
what vmap holds, in MB:

| | moving | after 40 s at rest |
| --- | --- | --- |
| New York | 179 | 98 |
| Four tilted cities | 415 | 113 |
| The same four, flat | 227 | 120 |
| The four tilted, one frame waiting | 400 | 151 |

So a map at rest gives it back, tilted cities take much more than flat ones, and one
frame waiting for the GPU instead of two hardly helps. At most 667 MB in all, 77 with
the map gone. The parts end over the same view of New York: what the second has more
than the first was left by the flights and cities before it.

**What a single frame needs.** All bytes that the vertices of one frame hand on
were counted here, in the same long run at 60 frames a second with a stand-in for the GPU:
its images, the pictures they fade from and the shadow map (24 bytes a vertex,
worked out and not read from the driver). The largest frame was 124 MB over New York, 133
and 153 in two runs of the flat cities, 239, 258 and 369 in three of the tilted ones. The order
is that of the phone's readings, and is what one would see if the driver kept
room for the largest frame it met. Three points do not prove it.

The largest frames were made of:

- the shadow map of a new place, both squares from above and from the sun in one
  frame: up to 139 MB;
- buildings drawn in the picture that fades as well as in the one that comes: up
  to 181 MB for that second picture;
- all buildings drawn twice as long as any of them rises.

**What changed.**

- A square of the shadow map is made over two frames, one square at a time. Frames read the one
  before it until then. Making starts up to 250 ms later where the last frame handed
  on more than 96 MB. When the sun moves all is still made at once.
- Where a fade would take a frame past 96 MB, only the ground fades. Buildings
  of the new tiles stand as high as those they replace, so they change place at once;
  distant ones where none stood come in by themselves. Past 96 MB for the
  image alone these show at once.
- Only the buildings that rise are drawn twice. Those behind them show through while
  they do; before, the ground did.

| Largest frame, MB | before | after |
| --- | --- | --- |
| New York | 124, 124 | 119, 104 |
| Four tilted cities | 369, 239, 258 | 167, 186, 192 |
| Four flat cities | 153, 133 | 161, 104 |

Each number is a run. Which tiles arrive together differs between runs, so single
largest frames do too. The median of a frame is the same, 60 MB in the tilted cities.
The largest shadow map in one frame went from 80 to 139 down to 36 to 40.
Flat maps have no buildings or shadows to save on: their two runs say nothing.

What is left in the largest tilted frames is the ground and buildings of a view
at zoom 14 as it comes in, 110 to 140 MB, and up to 90 of the ground it fades from.
Drawing the old ground only where tiles changed was tried: a fifth less of it on average, and
nothing off the largest frames, so it was left out.

## Needs a device

- Whether smaller largest frames make the driver keep less over tilted cities. The
  counts above are of what vmap asks for, not of what the driver sets aside.
- Which kind of memory it is: `/proc/self/smaps` lists the driver's memory a
  processor can reach, by size. Command buffers are in it. What the GPU alone
  uses, such as the room for shapes, should not be.
- That a map left and opened again no longer leaves memory behind on Android.
- What making the samples or the light map again costs in the first frame after
  a rest.
- The memory of the whole process, and frame times.
