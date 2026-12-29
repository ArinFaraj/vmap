# Review of the code outside drawing

Tiles and the network, styles and expressions, labels and text, sources and
typed data, offline regions, the camera and gestures, widgets, access, the web
worker, the examples and the guides, read as they stood at f0e15d9 and not only
what had changed. MapLibre GL JS 6.23.1 is the reference. [M] is measured or
shown by a test that failed before, [R] read, [J] judged. Nothing here ran on a
phone: Linux, a software GPU, Flutter 3.50.4.

## Mended, the weightiest first

1. **Features past the 64th combination of values in a tile took the paint of
   another** [M]. A map of areas, each in its own colour, was wrong in a dense
   tile. The limit is now 4,096. 4,000 different circles in a tile build in 5 to
   11 ms and take 53 draws.
2. **One odd value could lose a whole tile** [M]. Numbers without end, an index
   that is not a number, and options of the wrong type threw while the tile was
   built. They now give what MapLibre writes, or no value.
3. **What was lost to a bad connection stayed lost** [M]. A sprite sheet that
   could not be had was passed over in silence, and a range of the style's
   letters was never asked for again, so the map kept no icons, or vmap's own
   letters, until it was closed. Both are now asked for again with longer rests,
   and the sheet reaches `onError`. MapLibre does not ask again [R].
4. **The app did not have the last word after a turn of the mouse wheel** [M].
   `controller.stop()` and a jump of the camera left the wheel's zoom running,
   and over hills a jump was moved by a height held from before.
5. **Camera animations** [M]. An ease right after a jump left with the jump's
   distance as its speed; one over the 180th meridian with the world's. Padding,
   roll and lens were dropped while the map follows a place. A flight that only
   turns took one frame. After a held double tap the camera never came to rest.
6. **A paint change made while another ran** began from that one's end, so a
   value switched quickly jumped [M].
7. **Counts on circles moved off them, or went missing, with a marker on the
   map** [M], though their layer lets text overlap.
8. **A TileJSON's `scheme`, `bounds` and `minzoom` were not read** [M]. A source
   with rows from the south was drawn upside down.
9. **The credit was worked out in every frame** [M], each source's text and the
   background's brightness. Now only when one of them changes.
10. **Smaller** [M]: counts of clusters (`1k` for a thousand, points too few
    for a cluster, a radius of 0); negative whole numbers of a vector tile in the
    browser; the directory of a PMTiles archive read more than once; a line
    within a polygon crossed by another's edges; the stops of a heatmap's colours
    in any order.

## Left as it is

- Expressions are more lenient than MapLibre's where a value is missing or of
  another type. Of MapLibre's expression fixtures 1,176 agree and 155 differ,
  most of them where MapLibre gives an error and vmap a value [M].
  [style-support.md](../../style-support.md) says so.
- `easeTo` and `flyTo` leave a turn of the wheel under way running beside them,
  as MapLibre's do [R].
- `tileSize`, `encoding` and `sparse` of a TileJSON are not read.
- Hebrew gets no `text-letter-spacing`, which MapLibre gives it [R]. There was no
  font here to show it with.
- One entry of a sprite sheet that cannot be read loses the whole sheet [R].
- A page that a network puts before its sign-in, given as an answer for a range
  of letters, is kept for the session [R].
- Buildings hide names only in the first copy of the world, so not past the
  180th meridian [R].

## Checks

- MapLibre's render tests: 1,537 of 1,778. Beside a run of f0e15d9 on the same
  day one test differs, regressions/mapbox-gl-js#2762, which is timed and wavers.
- 903 unit tests pass; one fails only when run as root. All 132 GPU tests pass,
  and those of `vmap_scene`, `vmap_flutter_map` and the example.
- The code of the guides, `dart fix` and the names of the style spec pass.
- `tool/browsers.sh` passes in Chrome, 25 scenes.
- Expressions and broken style documents were tried with random input; no more
  faults showed.
- Not run: Firefox, WebKit, macOS, `tool/vulkan.sh`, `tool/robust.sh`, a phone.
  How the retries behave on a real mobile network needs a device.
