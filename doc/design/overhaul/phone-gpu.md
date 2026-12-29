# Failed frames on phone GPUs

A test on a phone (Android, Vulkan, an Arm GPU) had five refused command
buffers, after each of which the canvas drew the map until the app was started
again, two stops of 4 seconds, a native crash and up to 695 MB of graphics
memory. This is what was found, what changed, and what only a phone can show.

Read means read in the source of Flutter 3.50.4. Measured means measured on
Linux with a software driver at the phone's screen, 1080x2400 at 3 pixels a
point. The refusals themselves were not reproduced: here they were made on
purpose.

## How a submit fails

- Read (`lib/gpu/command_buffer.cc`, `command_queue_vk.cc`): on Vulkan it is
  refused when the command buffer cannot be ended, a fence cannot be made, or
  `vkQueueSubmit` answers out of memory or device lost. The Dart exception does
  not say which. Impeller writes it to the log as "Impeller validation: Failed
  to submit command", in release builds too.
- Judged: out of memory is likelier than a lost device, as the app went on
  drawing with the same device.
- Read (Arm, "Memory limits with Vulkan on Mali GPUs"): what vertices hand to
  pixels is kept until a pass is drawn, in a region of 180 MB on current GPUs.
  A pass that needs more may lose the device. The advice is to split passes
  and leave out what does not show.
- A vertex of `map.vert` hands on 148 bytes, one of `city.vert` 80, one of
  `cast.vert` 24. So 1.27 million flat vertices fill the region.
- Read: a refused submit calls its completion callback twice, and the second
  call crashes. vmap sends a frame without a callback and an empty command
  buffer with one after it, so only a refusal of the empty one can still crash.

## What a pass took

Measured, the most vertices in one pass of the phone test's tours. A tour goes
by the clock, so its worst frame differs from run to run.

| | Before | Now |
| --- | --- | --- |
| Hills under a finger, the ground's texture | 3.4 to 4.2 million | 0.55 million |
| Dense city with 1,000 moving things, the map | 1.72 million | 1.15 million |
| The same, the buildings' light map | 4.57 million | 2.29 million, twice |
| Country at zoom 7, the map | 1.13 million | 0.65 million |

At the bytes above, hills took 500 to 616 MB in one pass and now take at most
81. The light map was halved by the graphics memory work before this.

## What changed

- **A refused frame is dropped.** The frame before it shows, moved to the
  camera, and the GPU is asked again after 100 ms, then after twice as long
  each time. What no frame needs is let go, and from the second refusal within
  a minute on the shadows too. A sixth hands the map to the canvas. `onError`
  is told each time, with `willRetry` true while the GPU still draws. An
  upload that finds no memory is handled the same way; it threw into the app's
  paint before.
- **A pass has a limit of 96 MB.** Past it a flat map goes on in another image,
  buildings go into one of their own, and the ground's slots into several
  passes; slots that something else can stand in for wait a frame. The limit
  is about half of Arm's, as the count goes by averages. Over
  hills only the buildings are split ([review-3.md](review-3.md)), and beside an
  app's layers they are too ([city-with-layers.md](city-with-layers.md)). Buildings on their way in were drawn twice all
  the same, 263 MB over Paris; they are drawn once there now, 132 MB
  ([review-2.md](review-2.md)).
- **Large layers hidden at the zoom are left out** of the draws.
- **Tiles do not fade** where one picture takes more than the limit or the GPU
  was found too slow, as a fade draws the map twice.
- **The ground's texture keeps what it holds on Vulkan.** Impeller keeps the
  first render pass made for a texture, with the layout the texture had then.
  A texture never written has none, and a GPU may drop its contents at the
  start of every later pass. A texel is copied into it first now.
- `trimMemory` in a frame that showed the last one again let go of the tiles in
  view. It keeps them now.

## Memory

Measured, textures and buffers with those not collected yet, the most of a
tour: from 116 MB on a flat city to 381 MB over hills. Up to 158 MB of that are
samples and depth asked for as transient, which phones with tile memory need
not give room. Judged: most of what the phone
showed above this was what vertices hand on, which the limit bounds.

## Checks

- Measured, ten of the tour's steps with refusals made on purpose: after one to
  four in a step the GPU goes on drawing, with no other error. Six in a row
  hand the map to the canvas.
- All eight kinds of `tool/robust.sh` pass, without a fault. The GPU and unit
  tests pass, and MapLibre's suite in CI gives 1,536 of 1,778.
- Not run on a phone.

## On Vulkan with its layers on

`flutter test --enable-impeller` draws on Vulkan, with a software driver built
into the test shell, so the GPU tests and MapLibre's suite do as well (read,
`tester_main.cc`). Nothing there says that a call is wrong. `tool/vulkan.sh` runs
an app through Flutter's embedder library on a Vulkan device of its own, with
the validation layers on. It is a job in CI.

Measured, all 24 steps of the phone test and two kinds of the crash hunt. Three
faults were vmap's, and all three were in the build the phone had:

- **Two things on one binding.** `light.frag`, the light and shadow on a tilted
  city's ground, declared a light map it did not read. The shader compiler gives
  such a sampler binding 0, which is the vertex shader's uniform block. Vulkan
  leaves that undefined: a driver may read the wrong thing or crash. Whether it
  did on the phone is not known.
- **The glyph atlas** was read before anything was written to it, where icons
  come before the first glyph.
- **The warm up of the light's pipelines** read two textures never written.

The app also crashed in 6 of 27 runs there. Flutter was to blame, and vmap for
setting it off:

- To read the pixels of a decoded image (`Image.toByteData`) Impeller makes
  another renderer on the loading thread. Letting go of it calls
  `vkDeviceWaitIdle`, which waits for all the GPU is doing (read,
  `image_encoding_impeller.cc`, `host_buffer.cc`). The call does not take the
  lock that submits take, and Vulkan allows no submit beside it. The crash was
  inside that call in all four dumps kept, in the validation layer's own books.
- vmap read every height tile, picture tile and sprite sheet that way: measured,
  117 waits in one run of the crash hunt over hills and none, 0 now.
- An image the raster thread drew is read without any of it. `imagePixels` now
  draws the decoded image into one and reads that. The pixels are the same to
  the bit here, but not on every phone (see below). A picture of 259 by 131 takes
  about 1 ms more, not on the frame's thread.
- What a phone's driver does then is not known. A refused submit, a stall or a
  crash would all fit what the phone showed; judged, this is the likeliest
  cause of the native crash.
- An app that reads a decoded image itself still sets it off.
- The phone's record of the crash came later: a forbidden access to memory on
  the driver's own thread for finished work (`mali-event-hand`), with no frame
  of Flutter's. That fits the call above, which has the driver clear its list of
  work from one thread while another adds to it. It came in a scene that reads
  a sprite sheet as it opens, 22 frames behind, and no refused submit was told
  of there. Judged: the wait stays the likeliest cause. Work the driver gave up
  on would look the same.

What is still reported is Flutter's, and listed with the reason in
`tool/vulkan/known.tsv`. One to know of: Impeller writes to a texture without
waiting for frames that still read it, so new glyphs go into an atlas in use.
The glyphs beside them in the rows sent are written again with the same bytes.

## Heights read with a loss

The next run on the phone, the first with the change above, showed hills covered
in short dark and light flecks, with spikes. The run before had looked right.

- Read (`render_target.cc`, `allocator_vk.cc`, `capabilities_vk.cc`): Impeller
  marks what `Picture.toImage` draws into as open to loss. Where a Vulkan driver
  has `VK_EXT_image_compression_control` and offers it, the texture is kept in
  4 bits a channel. Decoded images are never marked. Current Arm GPUs have such
  a format (AFRC).
- The copy `imagePixels` read since the change above is such a texture. A height
  is spread over three channels, and the second starts over every 256 metres.
  Beside such a step a small error in a channel is many metres of ground.
- Measured, with a loss made on purpose (4x4 pixels, 4 bits a channel): flecks in
  rows along the lines where the second channel starts over, as on the phone but
  fewer. 6.8% of the saved picture of hills differs, 0.5% is allowed.
- Judged: this is the cause. That this phone's driver takes the format was not
  seen, only that everything fits.

`imagePixels` now reads noise first, once, and takes the first way that gives
every bit back: the copy as before, a copy in floats, or the decoded image
itself. Read: a picture drawn in a format the caller names is not marked for loss
(`dl_dispatcher.cc`), and Vulkan has every driver draw to that float format.
`imageReading` in `lib/src/platform/io.dart` says which way was taken. Slopes on
raised ground, sprite sheets and picture tiles are read the same way.

## Left

- `vmap_scene` still reads a model's pictures from a copy open to loss: colors
  and normal maps, where it costs a little sharpness (judged).

- Only a phone can show that the refusals, the stops and the crash are gone.
- Judged: the stops of 4 seconds are the raster thread waiting for the screen's
  next image, which Impeller does without a limit, while the GPU is stuck on
  earlier work.
- The light map still draws all buildings nearby twice, near and far.
- `map.vert` could hand on less: a line, a circle and a pattern never meet in
  one triangle, so they could share about 8 of its 33 numbers.
- A command buffer Impeller cannot make crashes the app in Flutter's own code.
