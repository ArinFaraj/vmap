# vmap bench

The app vmap is measured and compared with: the benchmark tour, MapLibre's
render tests, the side by side page and the README's pictures. The app to
copy from is `example/`.

`flutter run` shows a map of Erbil's old town. The bar along the top picks
the style, the place icons (none, the style's own, or vmap's pins), and the
layers: a few demo places with cards, a walking route, clusters, road names
that follow bends, and rotation. The compass button turns north up.

Compile time switches select the rest:

- `--dart-define=STYLE=liberty` starts on an OpenFreeMap style: `liberty`,
  `bright`, `positron`, `dark` or `fiord`. Without it the built in style is
  used, and `--dart-define=DARK=true` picks its dark palette.
- `--dart-define=NAMES=name:en,name` sets the label language order.
- `--dart-define=ZOOM=158`, `LAT` and `LON` (in millionths of a degree) set
  the starting camera. The zoom is times ten.
- `--dart-define=PLAIN=true` hides the bar and the demo places.
- `--dart-define=PINS=false` starts with the style's own icons instead of
  pins.
- `--dart-define=OVERLAY=true`, `LIVE=true` and `CLUSTER=true` start with the
  walking route, the route with a moving dot, or the clusters switched on.
- `--dart-define=SHOT=/path/file.png` saves a picture after twelve seconds and
  quits. On a desktop the map is shown at phone size, or at
  `--dart-define=FRAME=1200x560` logical pixels.
- `--dart-define=MODE=vmt` draws with vector_map_tiles instead, and
  `MODE=raster` with flutter_map's raster `TileLayer` in the benchmark.
- `--dart-define=ZOFF=1` reads a style one zoom level deeper, the way
  vector_map_tiles does.
- `--dart-define=TOUR=true` flies the scripted tour and prints frame timings.
  `STRESS=true` swaps in a tour of fast zooms.
- `--dart-define=HUD=true` shows the engine's counters over a bare map.

`tool/bench_device.sh` in the repository root builds a profile app, runs the
tour on an Android device with nothing cached and then again with the cache,
and prints both summaries.

`tool/quick_bench.sh` runs one lap again with the app already installed. It
writes `flags.txt` into the app's external files directory, which the app
reads at start: `laps=1` sets the number of laps, `labels=off` hides the
labels, and `style_file=<path on the device>` draws a style document from a
file.

`tool/fixed_views.sh` draws a set of views offscreen, on macOS or Linux, and
prints what a frame of each costs: draws, binds, bytes written, tile bytes,
Dart heap and paint time. Given an earlier run it prints both and says how
many pixels of each picture changed.

`tool/readme_shots.sh` draws the README's pictures, on macOS.

`flutter run --profile -t lib/tilt.dart` turns over a tilted Erbil and New York
and zooms over a flat Erbil, a minute in all. It prints a `TILT` line with the
skipped frames, the longest gap and the build and raster times of each; on
Android it writes them to `bench.json` in the app's external files directory.

In a browser: `flutter run -d chrome -t lib/main_web.dart`.

`flutter run -t lib/custom_layer.dart` shows a layer of an app's own: a lit
box in a street of Paris, drawn with its own shaders in the map's pass.
`hook/build.dart` compiles them.
