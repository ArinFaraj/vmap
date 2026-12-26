# Offline regions, a cache with a limit, and one set of workers

Step 3C of round 3. [M] was measured, [R] read in the source, [J] judged.

## Result

| Accepted when | State |
| --- | --- |
| A region with terrain draws after a restart with no network | Yes: Zermatt with hills, flat Paris and tilted Erbil, drawn in a new process with the server stopped, are the pictures drawn from the server, every pixel within 8 of 255 [M] |
| Deleting a region keeps tiles another needs | Yes, tested, also when one is asked for again with another area [M] |
| The cache stays under its limit | Yes: 256 MB unless `VmapCache.maxBytes` says otherwise [M] |
| The web start of step 2B is not slower | It is as it was, within 2 percent; with the page script 2 to 4 percent sooner, which is within what runs differ by [M] |

Beside that, new data of an app's shows 15 to 35 percent sooner, and a page
takes 10 to 15 percent less memory.

| Region | Tiles | On disk | Download, server on the same machine |
| --- | --- | --- | --- |
| Paris, zoom 14 | 262 | 55 MB | 2.5 s |
| Erbil, zoom 16 | 42 | 17 MB | 0.4 s |
| Zermatt with heights, zoom 12 | 789 | 73 MB | 3.2 s |

From OpenFreeMap itself the middle of Erbil down to zoom 16 took 2.4 s in the
built in style (42 tiles, 5 MB) and 6.4 s in Liberty, which has pictures of
the ground beside its tiles (49 tiles, 19 MB) [M].

`tool/offline_views.sh` repeats the check of the pictures in a minute and a
half, `test/offline_test.dart` the rest on a server of its own.

## Regions

`VmapOffline(config)` downloads, lists and deletes `VmapRegion`s. A map with
the same `VmapCache` draws from them by itself.

- **Apart from the cache.** Regions live in `offline/` in the cache
  directory, so neither the limit nor `clearCache` touches them. A map reads a
  region first, then its cache, then the network.
- **Files, not a database.** SQLite would add a native library to every
  platform. One file a tile is what the cache has always been.
- **Tiles go by the address the style names**, not by the one its TileJSON
  answers. Some servers put a date in that, and a region would be lost each
  week.
- **What two regions share is worked out from their areas** when one is
  deleted, not counted. A count that is wrong once, after a crash, stays wrong;
  an area cannot be.
- **What a region will hold is written down before anything is fetched**, so
  one deleted meanwhile leaves it that, and a download that broke off can be
  deleted or go on. The style and TileJSON are read before that, take the place
  of nothing kept until they parse, and hold up no other call.
- **Glyphs, sprites and other files beside tiles go only while every record is
  whole**, as a download still finds out which it needs. What stays goes with
  a later deletion.
- **While one record cannot be read nothing is let go**, since what it needs
  is not known. Records are flushed to the disk, tiles are not: one a power
  cut emptied or cut short is read from the network, and fetched again with
  the region.
- **A map never deletes a region's file.** A picture may fail to decode for a
  reason that passes, as an app in the background.
- **One isolate manages regions.** Calls wait for each other within an
  isolate only.
- **From the whole world down.** There is no least zoom to choose: the levels
  above an area are a few tiles, and without them zooming out shows nothing.
- **Heights have a ring of one tile more**, since hills are shaded and
  joined with the heights beside them.
- **Only the glyphs the tiles need.** Every label's text is worked out as the
  map does, with the joined forms of Arabic letters, and the ranges it takes are
  fetched last. All ranges of one font are 256 files.
- **A tile the server does not have is noted**, so it is not asked for again.
  403 and 410 count as 404 does, as some servers answer so for a missing tile.
  Vector tiles are packed with gzip, a third off in Paris.
- **The style and its TileJSON are asked for anew when there is a network**,
  for three seconds at most, and read from the region when there is none.
- **A download runs on an isolate of its own**, eight tiles at a time, tries
  a failed one twice more, and stops when the network fails 24 in a row or the
  disk is full. A tile the server refuses is a failure of that tile alone.

A tile that lies outside every region, as one at the horizon of a tilted map,
is still asked for, and its failure reaches `onError` as any other.

## The cache's limit

The map adds up what its workers write. Past 95 percent of the limit an
isolate drops the files used longest ago until 80 percent are left: tiles
first, glyph ranges last, and never the style, its sprites or a TileJSON, which
are small and without which nothing shows. What the older `downloadRegion`
fetched is marked and stays, whatever its size.

A tile's age is when it was last read, not when it was fetched [R].

## One set of workers

Each source used to start its own isolates, two for tiles and one for GeoJSON,
and each change of GeoJSON data started a new one. Now a map has
`VmapConfig.workers` isolates in all, 2 unless the app says otherwise.

- A source opens a session on each of them, and GeoJSON one on the least
  taken. A source that closes drops its queued tiles, and the isolates stay.
- The compiled style, the glyph ranges and the icon sizes are held once a
  worker, not once a source. The style is sent again only when more than data
  changed in it.
- The data of a GeoJSON source goes to its own worker alone. It used to go to
  every worker of every source.
- A worker that dies is told of through `onError`, and its sources start on a
  new one after a rest. GeoJSON that cannot be read fails its source alone.
- The first source on a worker speaks to it as before, so the page script of
  step 2B needs no change.

Replacing a GeoJSON source 60 times over Liberty in Erbil, profile build,
Linux, median, old and new in turns [M]:

| Points | Main thread before | now | On the map before | now |
| --- | --- | --- | --- | --- |
| 10 | 8.9 ms | 4.9 ms | 31 ms | 19 ms |
| 5,000 | 25 to 28 ms | 19 to 22 ms | 111 to 125 ms | 90 to 102 ms |

What is left on the main thread for 5,000 points is copying them to the
worker. Typed data, in round 4, is what does away with that [J].

The other side: a large GeoJSON document is read on a worker that also builds
map tiles, which wait for it. `workers: 3` gives them room [J].

## A page's memory

Chrome, 1280 by 800 at two pixels to one, after a look round the view [M]:

| View | Before | Now | MapLibre GL JS |
| --- | --- | --- | --- |
| Flat Paris | 178 MB | 154 MB | 88 MB |
| Tilted Erbil | 158 MB | 140 MB | 78 MB |
| Tilted New York | 169 MB | 148 or 164 MB | |

- The corners of roofs were kept in every tile for the canvas renderer, which
  a map on the GPU never uses. They are left out, on every platform.
- The first frames made Flutter add a canvas over the map and keep it, 16 MB
  at this size. They now go under the map's page elements. In some runs one
  is still made, which is the second number for New York; why was not found.
- The canvas a sprite sheet is read through, 2 MB, is let go at once.

Where the 140 MB in Erbil are: 55 MB is a Flutter page with nothing on it, 49
MB the map's picture, its depth and the one on the page, 21 MB the two
workers, 14 MB the rest of vmap. MapLibre has 35 MB of canvas and 20 MB each
for its page and workers. Being level with it is not possible inside Flutter;
its own canvas and the picture handed over between the two are the
difference.

Not done, as each costs something: workers could keep fewer of the tiles they
read (5 MB each in Paris), but then buildings and taps read them again.

## Checks

Render suite 1,418 in scope, floor 1,410. Four moves steady frame by frame.
Unit and GPU tests pass but for `net_test`'s folder that cannot be deleted,
which fails here as the tests run as root.

## Not checked

- A real phone: downloads on a mobile network, one that is left while the app
  is in the background, and a device that is full.
- Android, iOS, macOS and Windows. The code is the same on all, and only
  Linux was run.
- Backups: on iOS a folder of the app's own is backed up unless the app marks
  it. An app that keeps large regions should.
- Firefox and Safari memory. Only Chrome tells it.
