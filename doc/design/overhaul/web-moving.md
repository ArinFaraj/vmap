# A moving map in the browser

Measured on 2026-12-26 on Linux in headless Chrome with a software GPU, at 1280
by 800 points, ratio 2, beside MapLibre GL JS 6.23.1. Processor time, memory
and counts compare; frame times say nothing about a phone. [M] was measured, [R]
read in the source, [J] judged. The table of all views is
[versus-maplibre.md](../../versus-maplibre.md).

## Result

| Flat Zurich | Before | Now | MapLibre GL JS |
| --- | --- | --- | --- |
| Moving frame, all threads, ms | 9.8 | 2.8 | 5.7 |
| Moving frame, page's thread, ms | 6.2 | 1.7 | 3.8 |
| Memory of the page, MB | 131 | 111 | 65 |
| GPU textures, MB | 72 | 72 | 35 |
| First full picture, ms | 1,119 | 1,104 | 805 |

A moving frame takes less processor time than MapLibre's in six of seven views;
it took more in all seven. The globe still takes about three times as much.
The numbers before were taken some hours earlier, and the machine's pace
changes; old and new in turns gave 10.5 and 3.0. Page memory is 1.47 to 2.35 times MapLibre's, from 1.9 to 2.7. GPU textures and
the first picture hardly moved. [M]

## What was slow, and what changed

1. **Every frame of the map was a frame of Flutter's.** Flutter composites the
   whole scene and draws every canvas of the page again on its own thread, about
   half of the processor time of a frame [M]. A map that nothing follows, neither
   markers nor a widget that asks where a place is, now draws in the browser's
   own frame. Drags, flights, flings and wheel zooms all do. A wheel zoom sends
   no frame of Flutter's and a drag 8 of 169, for the widgets that react to it.
2. **Each frame was handed over as a bitmap.** `transferToImageBitmap` and its
   other half took 2.4 of the 4.2 ms left, and held a second buffer of the
   screen's size [M]. In Chromium the page now shows the canvas the map is drawn
   in. The canvas keeps its content (`preserveDrawingBuffer`), and before
   anything else is drawn in it, another map or a frame in several images, the
   frame on show moves to a bitmap. Keeping the content costs no processor time
   or page memory here [M] and one copy on the GPU a frame [R]; what that copy
   costs on a real GPU has to be measured on one. A map that opens with markers
   hands over bitmaps as before, as its frames wait for Flutter's.
3. **A third worker ran for letters.** It starts when a style asks for letters.
4. **The sky and the air of the globe had a canvas of their own.** They are two
   shaders in the map's pass.
5. **Files were asked for one after another.** A style's sprite picture and its
   index load together, and `vmap_start.js` asks for sprites and shaders
   before Flutter runs (and for the fonts when this was measured; see
   [lighter.md](lighter.md)). With 40 ms an answer a flat Zurich shows after 1,140 ms
   instead of 1,253, and after about 1,095 with Flutter's own files named in the
   page's head, as the README shows; MapLibre takes 1,063. New York and Zermatt
   gain nothing: they wait for the processor. [M]

A real mouse, all threads, ms a frame, two rounds [M]:

| | Before | Now | MapLibre GL JS |
| --- | --- | --- | --- |
| Wheel, Zurich | 16.5 | 15.4 | 17.0 |
| Wheel, New York | 23.3 | 20.4 | 28.7 |
| Drag, Zurich | 18.1 | 9.5 | 7.7 |
| Drag, New York | 25.7 | 20.4 | 19.6 |

A fault found on the way, older than this work: where Flutter takes a second
over a frame, a map going from the page to Flutter's canvas let go of its old
frame before the new one was there, and was empty for a frame. It came in 3 of
27 flights over hills here, and in none of 13 after the fix. [M]

## Flutter's part

An empty Flutter page takes 56 MB: 20 for its script, 18 for the thread it draws
on, 16 for one canvas. It holds 33 MB more on the GPU for its own drawing
buffer. [M] That is most of what MapLibre's whole page takes, so vmap cannot
reach MapLibre's memory. What vmap adds to it, 55 MB in Zurich, is less than
MapLibre's 67. Flutter needs 300 to 440 ms to start before any code of the app
runs. [M]

What an app can do:

- Every layer of widgets over the map is one more canvas of the page's size, 16
  MB at 2560 by 1600 [M]. All that lies over the map and is not split by another
  map or page element shares one [J].
- Leave markers out of a map that has none to show: they tie it to Flutter's
  frames.
- Use `vmap_start.js` and the preload lines in the README.

## Open

- **The globe,** 9.8 ms against 3.3. Its names in scripts vmap has no letters
  for are drawn with Flutter's fonts, on a canvas and in a plane of their own.
  Drawing them through a canvas of the browser into the letter atlas, as
  MapLibre does, would end that and change those letters a little. Not done, as
  the look was to stay.
- **The first picture of a dense view.** Two workers take 3.7 s of processor time
  between them in New York, spread evenly over reading, joining lines, cutting
  polygons and packing [M]. Workers built to WebAssembly may help [J].
- **GPU memory.** 33 MB more in New York is the light of its buildings, and the
  hills in Zermatt take 84 [M]. The letter atlas, 4 MB, could start smaller.
- **The globe draws some 30 frames after `onIdle`,** and then stops: names whose
  fonts came late fade in. The build before this work does it too. [M]
- Not checked: a real GPU, a phone, Safari. Firefox and WebKitGTK draw the same
  pictures as Chrome; their speed and memory were not measured.
