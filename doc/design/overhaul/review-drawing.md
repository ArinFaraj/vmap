# Review of the drawing code

The GPU renderer, its shaders and passes, the shadows' map, raised ground, the
globe, buildings, moving things, custom layers and `vmap_scene`, read as they
stood at 96e27be and not only what had changed. [M] is measured or shown by a
test, [R] read, [J] judged. Linux, a software GPU, Flutter 3.50.4: counts of
work compare, frame times say nothing about a phone.

## What a phone had shown

At 1080x2400 and 120 Hz, a city over hills had 11.0% of its frames late, with
the GPU behind in 30, and hills on the globe 5.7%, with the GPU behind in 2.

The likeliest cause of the first is the shadows' map [J]. While tiles came in,
it was drawn again whole about four times a second, each time up to 9 million
indices [M]. The second had more to do on the UI thread than on the GPU: many
draws of tiles whose buildings were not in view [J]. Both views also drew every
building of a tile when a corner of it was in view, and drew the ground's
pictures again while nothing on them had changed [M].

## What it costs now

Indices a frame, in thousands, while the camera turns or flies, 360x800 at
scale 3 [M]:

| | before | after |
|---|---|---|
| Paris over hills, all | 3,370 | 1,316 |
| of it the shadows' map | 356 | 37 |
| of it the ground's pictures | 198 | 28 |
| Hills on the globe, all | 2,580 | 739 |
| New York, flat, all | 1,529 | 1,150 |

- Hills on the globe took 93 draws a frame and take 40. The UI thread spent
  2.8 ms a frame there and spends 2.4 to 2.6, and 4.5 instead of 6.6 in the
  slowest of a hundred.
- Textures of Paris over hills fell from 129 MB to 109.
- The Alps and New York take the UI thread as long as before.
- A tile that joins the shadows' map costs 0.1 to 1 million indices. When the
  camera has gone so far that the wide map moves, it still costs up to 6
  million at once.

## Mended, the weightiest first

1. **Buildings out of view were drawn** [M]. A tile's buildings are now kept in
   parts that lie together, and only the parts in view are drawn
   (`PartsInView`). The tile workers put them in that order.
2. **The whole shadows' map was drawn again for each new tile** [M]. Only the
   part that changed is.
3. **Pictures on raised ground were drawn again though they were the same** [M].
4. **A map over hills or on the globe did not come to rest** [M] until the
   longest way ever told to a moving thing was over, even when that way had
   been cut short. It rests when nothing is on its way.
5. **Shadows stayed without their building** [M], where new data took away the
   buildings of a tile in view.
6. **A custom layer taken off and put back while it loaded lost what it had
   made** [M]: the first load, ending late, let go of it.
7. **Thin bright lines under names** [M]. The row under the last glyphs of the
   atlas was never written, and a new texture holds whatever was there before.
8. **Dashes and gradients stayed away** when the GPU had refused their texture
   once, and **icons could wait for ever** when the sprite sheet changed while
   one was loading [R]. No test shows these two.
9. **The first picture of a map with hills was at rest late** [M]. Finer heights
   blend in over 0.4 s each, on a map that nobody had seen whole too. They come
   in up to 2.5 times faster until then, in steps no longer than 1/24 s.
   Zermatt in Chrome is at rest after 1.0 s, from 1.26. MapLibre takes 0.7.
10. **Fog was laid over far buildings** [M] in a style with a sky and a layer on
    the ground after its buildings, as Liberty, tilted past 60 degrees, once a
    pass could not hold them all. The haze jumped as the map turned.
11. **Buildings in a style without vmap's look were counted too small** [R]: 80
    bytes a vertex where the shader hands on 100. The limit on what one pass may
    hold was passed by a quarter there, still under the 180 MB that Arm's GPUs
    keep.

## After a longer run on a phone

- **A canvas that never drew** [M]. A new map called itself drawn by the canvas
  until its shaders had loaded, so a test that watches `drawingWith` read that
  the GPU renderer had given up. It now says the GPU from the start. On a phone
  a renderer that gives up stays off as long as its map lives [R].
- **Frames over New York** [M], a quarter turn while tiles come in, 478 frames
  at 60 a second: half of them send 59 draws, 98 of 100 fewer than 112. Three
  frames, in which the wide shadows' map moved, sent up to 717, because roofs
  lie apart in the buffers and each group was a draw. Walls between two groups
  are now drawn along where that is cheaper: 211 draws, and 2.8 million indices
  in the frame instead of 2.5.
- **Spreading the wide map over frames was not done.** It moves in about one
  frame of 160, and a phone had 4 to 7% of its frames late [J]. What can be
  split without a wrong picture is the view from above, which no frame reads:
  it could be drawn a frame ahead of the rest.
- **The slowest frames here are those in which Dart collects garbage** [M]: 5 to
  7 of 478 in five of six runs and none in the sixth, 2 to 3.5 ms in all where
  the others take 1, and nearly all of them among the slowest 5%. The tile
  workers share the heap with the map, so their garbage stops it too. That is
  the next thing to look into.
- `stats.shadowsDrawn` counts how often the map of shadows was drawn, and the
  lines in `stats.timings.slowPaints` hold it.

## Left as it is

- Buildings with a pattern or an opacity each, and a single tile, are not split
  into several passes. What an app's own layers hand on is not counted.
- `city.vert` could hand on 64 bytes instead of 80.
- A GPU once found slow is taken for slow until the map is made again.
- Raised ground breaks where a height source has deep tiles and lacks the
  coarser ones over them.
- `vmap_scene` reads a model's pictures from a copy stored with loss.
- A tile of buildings that vanishes in view with none in its place would keep
  its shadow until the map of shadows moves. Not seen [R].

## Checks

With the review of the code outside drawing and the mend of the memory a closed
app kept, both joined:

- MapLibre's render tests: 1,537 of 1,778, and no test changed beside 96e27be.
- All 135 GPU tests, and 899 unit tests; one fails only when run as root.
- The nine saved pictures of vmap's own style are the same to the last pixel.
- `vmap_scene`'s tests, and `tool/vulkan.sh` with validation layers.
- `tool/robust.sh` moves, jumps, styles and fingers, and all 25 scenes of
  `tool/browsers.sh` in Chrome.
- Not run: Firefox, WebKit, macOS, a phone. Whether the late frames are gone
  needs the phone.
