# The built in style's saved pictures

`test/own_style_gpu_test.dart` draws the built in style by day and by night,
flat, tilted, with hills and as a globe, from the tiles in this folder, and
compares it with `pictures/`. A tile that is not here counts as one the server
does not have.

A picture passes while the mean colour of at most 0.5% of its 4x4 squares is
off by more than 6 of 255. What fails is written to `build/own_style/`, which CI
keeps with the run as `own-style-...`.

When the look is meant to change, look at the new pictures and save them in the
same commit:

    flutter test --enable-impeller --enable-flutter-gpu --update-goldens \
      test/own_style_gpu_test.dart

The map tiles are OpenFreeMap's of 2026-12-20: (c) OpenMapTiles, data from
OpenStreetMap (c) OpenStreetMap contributors, under the ODbL. The heights are of
the Terrain Tiles data set
(https://github.com/tilezen/joerd/blob/master/docs/attribution.md).
