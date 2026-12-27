# The first picture in a browser

How soon the map shows after a page starts, where the time goes, and what was
changed. [M] was measured, [R] read, [J] judged.

## Result

The first full picture comes 50 to 250 ms sooner than before in the seven usual
views and 0.7 to 0.9 seconds sooner with hill shading. It is still behind
MapLibre GL JS 6.23.1 in six of the seven, 1.19 to 1.84 times as long, and ahead
in a tilted Paris. A first part of the map stands before MapLibre's in three of
seven views, and half of it in one. The finished pictures are the same as before
to a rounding step in the eight views compared [M].

Medians of 7 loads in ms, Chrome on 4 processors with a software GPU, tiles
from the same machine, drawing calls left out so that the GPU's work does not
count [M]. "Part" is the first frame with a tenth of what the last one draws,
"half" the first with half of it, "full" is the map saying it is done. "Early"
is with `vmap_start.js` in the page. On a globe and on raised ground the bare
sphere or ground counts as part of the picture, so there only "full" tells.

| view | full before | part | half | full | early: half | early: full | MapLibre part | half | full |
|---|---|---|---|---|---|---|---|---|---|
| Zurich, flat | 1048 | 832 | 945 | 996 | 703 | 858 | 726 | 759 | 825 |
| Paris, flat | 1739 | 1025 | 1323 | 1535 | 1183 | 1340 | 1237 | 1237 | 1293 |
| Paris, tilted | 1235 | 865 | 1013 | 1169 | 845 | 1081 | 1141 | 1195 | 1244 |
| New York | 1714 | 989 | 1279 | 1586 | 1212 | 1453 | 1107 | 1200 | 1306 |
| Erbil | 1637 | 913 | 1248 | 1388 | 852 | 1349 | 851 | 926 | 965 |
| Zermatt, raised | 1170 | - | - | 1115 | - | 1114 | - | - | 837 |
| globe | 1110 | - | - | 982 | - | 934 | - | - | 535 |

Hill shading, 5 loads:

| view | full before | full | MapLibre full |
|---|---|---|---|
| Zermatt, flat, shaded | 2162 | 1336 | 601 |
| Zermatt, raised, shaded | 2512 | 1658 | 1049 |
| Matterhorn, raised, shaded | 2222 | 1549 | 1081 |

The same build differs by 50 to 100 ms from one run to the next, so
differences under that are noise. Erbil's half came at 1,024 ms in another run.

## Where the time goes

New York and the globe, traced [M]:

- 0 to 310 ms: Flutter starts. The app's `main` runs at about 310 ms. MapLibre
  has asked for its first tiles by then. vmap cannot shorten this; the page can
  use it, with `vmap_start.js`.
- 310 to 500 ms: the style is fetched and read, and the workers load.
- 500 to 600 ms: the first frame sets the GPU up and holds the page's thread for
  about 100 ms.
- 500 to 1,800 ms in New York: 39 tiles are built in two workers. All four
  processors are full, so what counts is the processor time of the whole page:
  4.7 s, against MapLibre's 2.6 s. About 1.5 s of threads' time went to V8
  compiling WebAssembly functions anew.
- In Erbil and on the globe the letters of vmap's own fonts came last: a third
  worker started once the tiles were there, and drew for 0.2 to 0.5 s while the
  tile workers stood idle.
- With hill shading 47 tiles of heights were shaded 149 times.

## What was changed

- **Hills are shaded once.** A tile was shaded again whenever one beside it
  came. Now those wait first that have all their neighbours, and one that
  shows is shaded again only when no neighbour is still to come: 49 shadings for
  47 tiles. A tile being shaded no longer keeps a download waiting.
- **Long functions are cut up** (`lib/src/apart.dart`). V8 compiles a hot
  WebAssembly function again as a whole, and dart2wasm folds everything called
  once into its caller, so a few functions of 20 to 36 KB took 100 to 260 ms of a
  thread each. With `wasm:never-inline` on the steps of placing, painting and
  reading a style, compiling fell from 1,530 to about 920 ms in New York. The
  file grows by 1 KB.
- **Tiles that come close together are drawn together**, at most every 80 ms
  until the first picture is whole, and labels are placed at most every 250 ms
  meanwhile. Before, each of 39 tiles had a frame and a placement of its own.
- **The first frame waits for the workers.** A browser holds back what a page
  sends a worker until the page has seen the worker's script run [M]. The first
  frame on the GPU came just before that and held the workers' work up for
  100 ms. It now comes after, within 150 ms.
- **Letters are drawn by the tile workers**, over a channel of their own, so
  no third worker starts. The fonts load as soon as a tile brings text that
  needs them. All letters of a frame are asked for at once, and their distance
  fields take a third less time (861 to 504 ms for 1,782 glyphs in the Dart VM).
- **Fonts are read from Dart's own memory.** Every two bytes read while shaping
  were a call out of WebAssembly.

## Tried, no gain

- Workers fetching glyph ranges and sprite indexes themselves instead of
  through the page: the full picture is not sooner. Part of Erbil shows about
  75 ms sooner, but every file is asked for once a worker, which a server
  without cache headers would feel. Left out.
- Compiling only the shaders a view needs: within noise. The rest compile
  beside the page and cost little.
- Asking for the sprite index ahead on the page: within noise.
- From earlier work: WebAssembly workers, and far tiles built for buildings
  alone.

With V8 kept from compiling hot functions again (a browser flag no page can set)
New York takes 1,372 ms instead of 1,598 [M]: what is left to win by cutting
functions up is at most that.

## Checks

Unit tests pass but one that fails only as root, 77 GPU tests pass, and
MapLibre's suite gives 1,439 of 1,778 as before: 1,437 in one run, and the two
timed transitions (`regressions/mapbox-gl-js#2762` and `#6706`) that a busy
machine fails pass on their own. 120 loads in a row all finished.
`tool/steady.sh` finds all four moves steady in Chrome, and `tool/browsers.sh`
passes every scene in Chrome, Firefox 162 and WebKitGTK 2.52.

Joined with the render test and GPU memory work: 84 GPU tests pass, the suite
gives 1,536 as that work does (1,535 in one run, `#2762` again), five views look
the same as without this work, and the first full picture goes from 1,739 to 1,547 ms
in New York, 1,659 to 1,387 in Erbil, 1,159 to 1,023 on the globe and 2,319 to
1,419 in a flat shaded Zermatt. The browser checks ran before the join only.

## Not checked

- A real GPU, a phone and Safari. With more processors than work, the compiling
  should matter less and the waiting more [J]. While the map moves, letters now
  share a worker with tiles; whether names come later on a phone needs a look.
- A slow network. All tiles came from the same machine.

## What is left

Most of what is left is Flutter's start (about 200 ms more than MapLibre's)
and the processor time of code that runs for the first time. Pages that need the
map early should use `vmap_start.js`. Letters could be split over both tile
workers, and hills shaded in the tile workers too [J].
