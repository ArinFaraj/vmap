# Names on the globe, and the first picture of a dense city

Measured on 2026-12-27 on Linux in headless Chrome with a software GPU, at 1280
by 800, beside MapLibre GL JS 6.23.1. Processor time, memory and counts compare;
frame times say nothing about a phone. [M] was measured, [R] read in the source,
[J] judged.

## Result

| | Before | Now | MapLibre GL JS |
| --- | --- | --- | --- |
| Globe, moving frame, all threads, ms | 8.2 | 2.0 | 2.3 |
| Globe, moving frame, page's thread, ms | 3.1 | 1.2 | 1.4 |
| Globe, first full picture, ms | 939 | 991 | 481 |
| New York, first full picture, ms | 1,664 | 1,527 | 1,082 |
| New York, processor time until then, s | 4.6 | 4.1 | 2.1 |
| New York's 39 tiles in two workers, ms | 948 | 753 | |
| The same tiles in the Dart VM, one thread, ms | 730 | 615 | |

Medians of 5 loads, 9 for the tiles alone [M]. The tiles alone also take less in
tilted Paris (447 to 381 ms), flat Zurich (320 to 258) and Erbil (424 to 397),
but the first pictures there stay within what one run differs from the next. The
first picture of the globe comes about 50 ms later, as its letters are now
waited for. [M]

## Names in any script

A name in a script the map had no letters for was drawn with Flutter's fonts
on a canvas of its own, which Flutter composites in every frame. Its letters
are now drawn once with the device's fonts and kept in the letter atlas as
distance fields, 48 pixels an em, as MapLibre draws them [R]. On the web the
glyph worker draws them on a canvas off the page, elsewhere Flutter draws one
sheet of them. The globe has one canvas fewer. Letters in several colours,
such as emoji, go the old way.

- **What is one letter.** A word of joining letters is drawn whole. Elsewhere it
  is a cluster with its marks, a sign that stacks the next consonant, and the
  vowels written after their letter.
- **A fault this ends.** In styles with glyph ranges Hindi, Bengali, Tamil,
  Khmer, Burmese and Sinhala were set a character at a time and misspelled. They
  go to the device's fonts now, as in MapLibre.
- **The atlas** starts a quarter as tall, 1 MB, and grows to 4. A full one is
  filled anew with what the screen shows, at most every 600 frames.

## Building tiles

Every message the workers send for New York, Paris and Zurich is the same to the
byte as before [M]. In Erbil a tile sometimes comes before its letters and
sends its names after, in the old build too.

- **Tiles past zoom 14** are cut from their ancestor. Its shapes were read again
  for each of up to 64 of them; now once, with the bounds of each, and a shape
  wholly in a tile is moved there only when a layer draws it.
- **Triangles and convex roofs of four corners** get the triangles earcut would
  give them without it.
- **Round line ends** take their turns from a table.
- **A browser holds back a timer set by a timer for 4 ms.** Each tile waited for
  one. It waits for a message to itself now.

## What did not pay

- **Workers in WebAssembly.** 939 ms against 902 for the script before this work,
  and 265 KB more to download, compressed. As it comes, dart2wasm is 3.8
  times slower, since it copies typed lists to the browser byte by byte; the 939
  is with lists copied by hand. [M]
- **Far tiles built for their buildings alone.** 14 of New York's 39 tiles only
  stand buildings past the ground. Leaving out their ground saves about 60 ms
  and 4 of 61 MB, but each has to be built again as the camera nears it, so a
  moving map would work more. [M, the last part J]

## GPU memory

Nothing clear and cheap was left. New York's 33 MB more are the light of its
buildings: a map of 16 MB, a depth buffer as large to draw it, and a soft one of
4 [R]. The depth buffer could go between uses, but a moving map would make it
again four times a second.

## Checks

The render suite passes 1,439 of 1,778 once joined with the smaller downloads,
as many as before this work. Alone it passed 1,435, and the build before it
1,436 on the same machine; the one apart, `regressions/mapbox-gl-js#2769`, is a
transition by the real clock and passed alone. Why `real-world/nepal`, `norway`
and `uruguay` failed in both and pass once joined was not traced. All 72 GPU
tests pass, the unit tests but the one that cannot run as root, and the `leave`
and `dive` moves of `tool/steady.sh` are steady. [M]

## Open

- Where the first picture of New York still goes: 26 tiles in MapLibre against
  39, and scripts that run for the first time.
- Not checked: a phone, a real GPU, Safari and Firefox. The letters come from
  the device's fonts, so they look different on each.
