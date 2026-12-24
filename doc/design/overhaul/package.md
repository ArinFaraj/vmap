# vmap as a package

A review of vmap 0.31.2 as something an app depends on: the first hour with
it, its public API, what it costs, and how it compares. It ends with an API
for 1.0. No engine code was changed.

Every claim says where it comes from: **measured** (run for this review),
**read** (in the source or on a linked page) or **judged** (an opinion).
Measurements used Flutter 3.50.4 in a Linux container with a software GPU
driver, and headless Chrome. Nothing here says how fast vmap is on a phone.

## Result

vmap's base is right and should be kept: one declarative widget, widget
markers in the map's own frame, no key, no native SDK, and a small download.
The parts around it are not ready for a promise of stability. Failures are
silent, the offline path has holes, and a common task takes untyped JSON.

The field has moved. [maplibre 0.5.0](https://pub.dev/packages/maplibre),
published 2026-12-22, draws on all six platforms with a Rust engine, with
the globe, 3D terrain, typed layers, user location and offline regions
(read). "Every platform" and "3D" no longer set vmap apart. What still does
(judged):

- **Size.** vmap adds 1.5 MB compressed to a Linux app, maplibre 10.1 MB
  (measured).
- **Dart to the bottom.** No prebuilt library to download at build time, and
  apps can reach into the frame, which custom layers and models will need.
- **Labels and widgets as one system.** Map labels keep clear of widget
  markers, and Arabic script and Syriac need no setup.

The five changes that matter most, in order:

1. **Fix what fails silently** (9 defects below, most of them small). They
   break promises the README makes today and need no API change.
2. **Make offline real**: regions with a name that can be listed and
   deleted, a cache limit, terrain and glyphs included, no map needed.
3. **Typed data with taps on it**, keeping JSON as the way out.
4. **One list of options, split by lifetime**, so that a setting that cannot
   change on a live map cannot look as if it did.
5. **Close the table stakes**: user location, camera limits, opening on an
   area, the reason a camera moved, compass and scale bar, accessible
   markers.

## Three apps from the README alone

Each began with `flutter create` and `flutter pub add vmap`, and used only
the README. The container cannot reach OpenFreeMap, so the apps that needed a
base map drew Overture Maps PMTiles archives instead. **The default style
with its default tiles was therefore not seen.**

| App | Result (measured) |
| --- | --- |
| A map with markers, Linux | Draws the marker and its name. Two snags stopped the first try |
| Own data with taps, Chrome, `--wasm` | 60 clustered points draw; a tap reports the cluster, and the camera zooms to split it |
| 3D with offline, Linux | Manhattan in 3D and the Alps on raised ground draw. Download reports success. The next start without a network was blank |

### Snags

| # | What happened | Basis | Fix |
| --- | --- | --- | --- |
| 1 | `runApp(const MapPage())` with the README's widget throws `Null check operator used on a null value`: the map's `Stack` needs a `Directionality`. The README imports only `widgets.dart` and says "That is a whole map" | measured | Give the `Stack` a fixed alignment, and print a whole `main.dart` |
| 2 | On Linux the map draws with the canvas until a line is added to the runner. The error says so clearly, but only a debug build prints it | measured | Keep the message. Ask Flutter for a switch a plugin can set |
| 3 | With no network, the default map keeps its loading cover up and `onError` hears nothing | measured | Defect 1 |
| 4 | The offline sample uses `dir.path` and never says where `dir` comes from | read | Name `path_provider` in the sample |
| 5 | Clustering has no sample. The app has to know `cluster`, `cluster_id`, `point_count`, two filters and `clusterExpansionZoom` | measured | Task 3 below |
| 6 | Highlighting a tapped feature takes a source id, a `promoteId`, a `case` expression and a state list. A feature without an id does nothing, with no message | measured | Task 5 below |
| 7 | A misspelt layer type, property, source or expression, and an edit of a layer that does not exist, all pass in silence | measured | Report style problems once each |
| 8 | A widget test holding a `Vmap` whose tiles are not loaded fails with "A Timer is still pending" | measured | Defect 9 |

## Defects found

All are in 0.31.2. None needs a new API.

| # | Defect | Evidence | Size |
| --- | --- | --- | --- |
| 1 | A source that cannot start is not reported. `engine.error` holds it, `onError` is not called, and the loading cover never goes. `worker.dart:238` stores the error and tells nobody | measured | small |
| 2 | A style that fails to load is never asked for again: one request in 10 seconds, though the server was healthy for the last 9. The README says the map keeps retrying | measured | small |
| 3 | A request can hang for good. `io.dart:32` awaits `getUrl` before the 20 second timer starts, and `connectionTimeout` does not cover a proxy that accepts and stays silent. Four tiles stayed in flight for 72 seconds, with no error, no retry and no `onIdle` | measured, also alone in a 20 line script | small |
| 4 | A region downloaded from a PMTiles source without a `maxzoom` in the style does not show offline. `worker.dart` reads the archive's header from the network at each start. With `maxzoom` written in the style, the same cache draws | measured both ways | small |
| 5 | `downloadRegion` leaves out terrain: it takes the vector and raster sources, not the ground's (`engine.dart`). Sprites and glyph ranges are kept only once a label has used them | read | medium |
| 6 | Styles are not compared by content when the palette was made with `copyWith`: `VmapStyle` compares palettes with `identical`. Ten equal rebuilds asked for the TileJSON 9 times. `VmapRenderOptions` has no equality at all | measured | small |
| 7 | An area across the 180th meridian breaks. Fitting Fiji gives zoom 0.02 at longitude -1, and `VmapBounds.around` two points 2 degrees apart spans the world. `downloadRegion` would then loop over no tiles (that last part read, not run) | measured | small |
| 8 | Markers ignore raised ground. On the Matterhorn a marker stood 19 pixels below a map label at the same place, at zoom 11 | measured | medium |
| 9 | `onStyleLoaded` is documented as called each time and is called once per map. The 3 second delay in `engine.dart` is not cancelled by `dispose`, which is what fails widget tests | measured | small |

Defect 3 was seen behind this container's proxy. How often a phone meets a
silent proxy or captive portal is not known.

## The API as a whole

dartdoc lists 457 public entries over five libraries; `VmapEngine` alone has
38 and `Vmap` 32 (measured). dartdoc reports no warnings, and pub.dev gives
160 of 160 points (measured).

| Part | Answer | Reason, gain, cost and risk |
| --- | --- | --- |
| One declarative widget | **keep** | Users of the wrappers ask for it ([mapbox #821](https://github.com/mapbox/mapbox-maps-flutter/issues/821)). Nothing to gain by changing it |
| `VmapController` as a `ChangeNotifier` with the camera | **keep, trim** | Reads at once, no waiting for a map. Queries and downloads move off it, since before a map exists they answer an empty list or throw |
| Style, overlay and the rest written out three times | **rework** | `Vmap`, `VmapEngineOptions` and the `VmapEngine` constructor repeat ten settings, with two names for some (`edits` and `styleEdits`, `text` and `textStyle`). Cost: breaks most apps. Risk: low, the compiler finds each use |
| `network`, `rendering`, `fonts` read once | **rework** | A change is ignored in silence. Moves to `VmapConfig`; debug builds assert that it stays the same |
| `VmapOverlay` as JSON maps | **rework** | Typed data in front, JSON kept behind it. Gain: the compiler catches what is silent today. Cost: a layer per type to write, best generated from the style spec. Risk: two ways to do one thing |
| `VmapStyleEdit` | **keep, move** | Good, and part of the style. Moves into `VmapStyle` |
| `featureStates` and `tappableLayers` | **replace** | Both name by string something declared elsewhere. They become `states` and `onTap` on the data itself. State for the base map's features stays available |
| `onTap` with `onFeatureTap` | **rework** | Both fire for one tap, at different times. Data taps first; `onTap` gets what nobody took |
| `onCameraMove`, `onCameraIdle` | **rework** | No start and no reason, so an app cannot stop following the user when a finger moves the map |
| `VmapError` | **rework** | One type and a kind is right. Add whether it will be tried again, the source or layer, and a kind for style problems |
| `VmapEngine` public members | **rework** | `paint`, `debugLabels`, `showCollisionBoxes`, `centerElevation`, `paintsMapOnCanvas`, `drawsGlobe`, `fontsChanged` and `stats` serve hosts and tools. An app needs to make one, share it and dispose of it |
| `gestures.dart`, `engine_owner.dart` | **rework** | One `host.dart`, documented as allowed to change in minor versions |
| `web_worker.dart` | **remove from public** | Only vmap's own build uses it |
| `VmapStyle.document`, `VmapOverlay.applyTo`, `VmapStyleEdit.applyAll` and `same`, `VmapMarker.sameRoom` and `sameRooms` | **remove from public** | Engine details on value types |
| `VmapPins` | **keep, move** | Useful look, but it makes every app depend on `material_ui` for its icons. The set could be its own library; the dependency stays until then |
| `LatLng` from latlong2 | **keep** | Shared with flutter_map, so apps move without converting. flutter_map has doubts of its own ([#2206](https://github.com/fleaflet/flutter_map/issues/2206)). Risk: a dependency vmap does not control |
| `Vmap` prefix on every name | **keep** | Clear, and does not clash with Flutter or flutter_map |
| `VmapGestureOptions` | **keep** | Follows MapLibre GL JS and is well documented |

### Missing, against the other packages

| | vmap | maplibre 0.5 | mapbox 3.37 | google 2.20 |
| --- | --- | --- | --- | --- |
| User location | no | yes | yes | yes |
| Limit the camera to an area | no | yes | yes | yes |
| Open on an area | no | yes | yes | open request |
| Reason for a camera move | no | yes | not checked | a start event, no reason |
| Compass, scale bar | no | yes | yes | compass |
| List and delete regions | no | yes | yes | no |
| Change a request as it is made | fixed headers | yes | headers, at any time | none found |
| Snapshot | no | yes | Android, iOS | yes |

Read in each package's published source and issue list. vmap has no hover or
secondary click either, which maplibre has. Sign-in tokens that expire are a real gap:
`headers` is fixed when the map is made.

## Size and start-up

Release builds of the same small Material app (measured):

| Linux | `libapp.so` | Native library | Bundle without Flutter's engine, compressed |
| --- | --- | --- | --- |
| No map | 3.6 MB | none | 2.0 MB |
| vmap | 6.5 MB | none | 3.5 MB |
| maplibre 0.5.0 | 4.1 MB | 21.6 MB | 12.0 MB |

| Web, compressed | No map | vmap |
| --- | --- | --- |
| `main.dart.wasm` | 584 KB | 835 KB |
| `main.dart.js` | 591 KB | 750 KB |
| Tile worker | none | 203 KB |
| Shader bundle | none | 58 KB |

The web app with vmap was the README's bare widget and the one without a map
a Material app, so vmap's share of the Dart code is somewhat larger than the
difference. maplibre's changelog puts its first web map at about 2.8 MB
(read). vmap's two fonts add 304 KB before compression to every app, needed
or not.

A JSON style was ready 12 to 25 ms after `main` (measured). Time to the first
full map depends on the network and the GPU, and needs a phone. Android and
iOS app sizes were not measured: there is no Android SDK or Xcode here.

## Documentation and example

**Keep** the README's shape, `doc/style-support.md` and
`doc/platform-support.md`: they are honest and give sources. **Rework**:

- The README is the only guide. Move the tasks into `doc/guides/`, one page
  each, and compile their samples in CI. Snags 1 and 4 would have been
  caught.
- Correct three statements that are not true today: `onError` hears every
  failure, the map keeps retrying, and styles are compared by content.
- `example/` shows one page. pub.dev readers look there first; give it one
  page for each of the ten tasks below.
- Say in the first screen what vmap does not do, such as user location.
- `ROADMAP.md` and the design decisions disagree on the canvas renderer: one
  says flat buildings, the other allows sorted walls.

## Accessibility

**Rework.** For two markers the semantics tree held one node, labelled "Map"
and the marker's text, with a single tap action (measured). So a screen
reader cannot reach a marker, and a marker's `name` is never spoken. Also
(read): the credit is not a link and ignores safe areas, and nothing in `lib`
follows the system's text size or reduced motion.

For 1.0: each marker its own node, labelled by its name; the map answers the
increase and decrease actions with zoom; camera flights become jumps when
animations are disabled; label scale follows the text size, with a limit.
Keyboard control is already there and is ahead of most.

## Platforms

**Keep** the list and its honesty. The GPU path ran here on Linux with a
software driver and in headless Chrome (measured). Windows has still not
been run on a real machine. Flutter GPU is a preview, so a Flutter release
can break vmap: CI should also run Flutter's beta, and 1.0 should state which
Flutter versions it supports.

Users of the other packages report most trouble when an app comes back from
the background ([maplibre_gl #1228](https://github.com/maplibre/flutter-maplibre-gl/issues/1228),
[mapbox #298](https://github.com/mapbox/mapbox-maps-flutter/issues/298)).
vmap has no test for it. That needs a phone.

## The flutter_map adapter

**Keep, and publish.** It is 320 lines, its 15 tests pass (measured), and it
opens the largest group: flutter_map had 1.43 million downloads in 30 days,
vmap 1,163 (measured on pub.dev). People there have asked for vector maps for
years ([#159](https://github.com/fleaflet/flutter_map/issues/159)). vmap's
API should not break again right after it is published, so publish it with
the first release of the new API. Pass markers once: today the same list goes
to two layers.

## Tests and CI

**Keep** the MapLibre render suite with its floor, and the shaping tests.
Here 446 unit tests passed, 30 were skipped and 1 failed: "clearing the cache
goes past a folder it cannot delete" (measured). It takes away write
permission with `chmod`, which does not bind root, and the container runs as
root. It says nothing about vmap. The GPU tests and the render suite were not
run, because no engine code changed.

Gaps (read):

- The render suite runs after a merge to `main`, not on a pull request.
- No job builds the example for macOS.
- GPU tests run on macOS only. The Linux support on `linux-gpu-tests` would
  allow a cheaper job on each pull request.
- Nothing tests semantics, starting without a network, or the README's code.
- Apps have no way to test their own map pages. Add
  `package:vmap/testing.dart` with an engine that never uses the network.

## Issues

The tracker has no issues, open or closed; its 25 entries are pull requests,
two of them from outside (measured). So vmap's users say nothing yet, and the
other packages' users are the best evidence of what is wanted:

| What they ask for or complain about | Where | vmap today |
| --- | --- | --- |
| Widgets as markers | [google #24213](https://github.com/flutter/flutter/issues/24213), 350 votes, open since 2018 | has it |
| Desktop | [mapbox #12](https://github.com/mapbox/mapbox-maps-flutter/issues/12), [maplibre_gl #295](https://github.com/maplibre/flutter-maplibre-gl/issues/295) | has it, little tested |
| Tappable shapes | [flutter_map #385](https://github.com/fleaflet/flutter_map/issues/385), 112 votes | has it, through JSON |
| Offline that works with any source | [mapbox #935](https://github.com/mapbox/mapbox-maps-flutter/issues/935), [maplibre_gl #219](https://github.com/maplibre/flutter-maplibre-gl/issues/219) | defects 4 and 5 |
| Open on an area, keep the camera in one | [google #29181](https://github.com/flutter/flutter/issues/29181), [#25298](https://github.com/flutter/flutter/issues/25298) | missing |
| The 180th meridian | [flutter_map #1844](https://github.com/fleaflet/flutter_map/issues/1844), [#2022](https://github.com/fleaflet/flutter_map/issues/2022) | defect 7 |
| Changing requests, such as tokens | [maplibre_gl #158](https://github.com/maplibre/flutter-maplibre-gl/issues/158), [maplibre #610](https://github.com/maplibre/flutter-maplibre/issues/610) | fixed headers |
| Fast updates of GeoJSON | [mapbox #549](https://github.com/mapbox/mapbox-maps-flutter/issues/549), [maplibre #656](https://github.com/maplibre/flutter-maplibre/issues/656) | sends all data again; speed not measured |
| User location | [maplibre #282](https://github.com/maplibre/flutter-maplibre/issues/282) | missing |

Only the first page of each tracker was read.

## The API of 1.0

Four rules:

1. **Settings live where they last.** `VmapConfig` holds what is fixed for
   an engine's life: cache, headers, renderer, fonts. `VmapStyle` holds what
   the base map looks like, with its edits, languages, pins and terrain.
   `data` holds the app's own. What limits the camera is `VmapLimits`.
2. **One list.** `Vmap` and the flutter_map layer both take `style`, `data`,
   `markers` and `config`, and the engine takes the same.
3. **Typed first, JSON always possible.** `VmapPaint.expression` and
   `VmapData.json` take whatever the style spec allows.
4. **Nothing fails in silence.** Every failure reaches `onError`, says
   whether it will be tried again, and the map's state can be shown.

All samples were compiled: "before" against 0.31.2, "after" against stubs of
the proposed classes. The stubs draw nothing, so this proves the shape and
not the behaviour.

### 1. Show a map

Only the name of the parameter changes.

Before:

```dart
Vmap(
  initialCamera: const VmapCamera(center: erbil, zoom: 14),
)
```

After:

```dart
Vmap(
  camera: const VmapCamera(center: erbil, zoom: 14),
)
```

### 2. Place markers

The size is measured, the tap and the label belong to the marker, and a screen reader gets both.

Before:

```dart
Vmap(
  markers: [
    VmapMarker(
      point: citadel,
      name: 'Citadel',
      width: 32,
      height: 32,
      alignment: Alignment.topCenter,
      child: GestureDetector(
        onTap: showCafe,
        child: const Icon(Icons.location_on, size: 32),
      ),
    ),
  ],
)
```

After:

```dart
Vmap(
  markers: [
    VmapMarker(
      point: citadel,
      label: 'Citadel',
      anchor: Alignment.bottomCenter,
      onTap: showCafe,
      child: const Icon(Icons.location_on, size: 32),
    ),
  ],
)
```

### 3. Show your own points, clustered, with taps

`shops` is a decoded GeoJSON document in both. Tapping a cluster zooms in unless `zoomOnTap` is off.

Before:

```dart
Vmap(
  controller: controller,
  overlay: VmapOverlay(
    sources: {
      'shops': {'type': 'geojson', 'data': shops, 'cluster': true},
    },
    layers: const [
      {
        'id': 'clusters',
        'type': 'circle',
        'source': 'shops',
        'filter': ['has', 'point_count'],
        'paint': {'circle-radius': 18, 'circle-color': '#E5484D'},
      },
      {
        'id': 'shops',
        'type': 'circle',
        'source': 'shops',
        'filter': ['!', ['has', 'point_count']],
        'paint': {'circle-radius': 8, 'circle-color': '#1A73E8'},
      },
    ],
  ),
  tappableLayers: const ['shops', 'clusters'],
  onFeatureTap: (feature, point) async {
    if (feature.properties['cluster'] != true) {
      return openShop(feature.properties['name']);
    }
    final zoom = await controller.clusterExpansionZoom(
      'shops',
      feature.properties['cluster_id'] as int,
    );
    await controller.easeTo(
      controller.camera.copyWith(center: point, zoom: zoom),
    );
  },
)
```

After:

```dart
Vmap(
  data: [
    VmapData.geoJson(
      'shops',
      shops,
      layers: const [
        VmapCircles(radius: VmapPaint(8), color: VmapPaint(Colors.blue)),
      ],
      clusters: const VmapClusters(
        circles: VmapCircles(
          radius: VmapPaint(18),
          color: VmapPaint(Colors.red),
        ),
      ),
      onTap: (shop) => openShop(shop.properties['name']),
    ),
  ],
)
```

### 4. Draw a route

The path is a list of `LatLng`, so longitude and latitude cannot be swapped.

Before:

```dart
Vmap(
  overlay: VmapOverlay(
    sources: {
      'route': {
        'type': 'geojson',
        'data': {
          'type': 'LineString',
          'coordinates': [
            for (final p in path) [p.longitude, p.latitude],
          ],
        },
      },
    },
    layers: const [
      {
        'id': 'route',
        'type': 'line',
        'source': 'route',
        'layout': {'line-cap': 'round', 'line-join': 'round'},
        'paint': {'line-color': '#1A73E8', 'line-width': 5},
      },
    ],
  ),
)
```

After:

```dart
Vmap(
  data: [
    VmapData.path(
      'route',
      path,
      layers: const [
        VmapLine(width: VmapPaint(5), color: VmapPaint(Colors.blue)),
      ],
    ),
  ],
)
```

### 5. Highlight what was tapped

`VmapPaint.when` writes the expression.

Before:

```dart
// The layer's paint, in the overlay:
// 'circle-color': ['case', ['==', ['feature-state', 'picked'], true],
//     '#E5484D', '#1A73E8']
Vmap(
  overlay: overlay,
  onFeatureTap: (feature, point) => setState(() => picked = feature),
  featureStates: [
    if (picked != null) VmapFeatureState.of(picked!, const {'picked': true}),
  ],
)
```

After:

```dart
Vmap(
  data: [
    VmapData.geoJson(
      'shops',
      shops,
      layers: const [
        VmapCircles(
          color: VmapPaint.when('picked', yes: Colors.red, no: Colors.blue),
        ),
      ],
      states: {
        if (picked != null) picked!: {'picked'},
      },
      onTap: (shop) => setState(() => picked = shop.id),
    ),
  ],
)
```

### 6. Move the camera

Before:

```dart
await controller.flyTo(
  controller.camera.copyWith(center: citadel, zoom: 16),
);
await controller.fitBounds(oldTown, padding: const EdgeInsets.all(40));
// Opening on an area: not possible before the first layout.
```

After:

```dart
final arrived = await controller.flyTo(center: citadel, zoom: 16);
await controller.fitBounds(oldTown, padding: const EdgeInsets.all(40));
// Opening on an area:
const map = Vmap(bounds: oldTown);
```

### 7. Change the look and the language

Before:

```dart
Vmap(
  style: const VmapStyle.url(liberty, nameKeys: ['name:en', 'name']),
  styleEdits: const [
    VmapStyleEdit.paint('water', 'fill-color', '#2a6fdb'),
    VmapStyleEdit.visible('building', false),
  ],
)
```

After:

```dart
Vmap(
  style: const VmapStyle.url(
    liberty,
    languages: ['en'],
    edits: [
      VmapEdit.paint('water', 'fill-color', Color(0xFF2A6FDB)),
      VmapEdit.visible('building', false),
    ],
  ),
)
```

### 8. 3D with terrain

Before:

```dart
Vmap(
  maxPitch: 85,
  initialCamera: const VmapCamera(center: erbil, zoom: 12, pitch: 70),
  overlay: const VmapOverlay(
    sources: {
      'dem': {
        'type': 'raster-dem',
        'tiles': [elevation],
        'encoding': 'terrarium',
        'maxzoom': 15,
      },
    },
    terrain: {'source': 'dem', 'exaggeration': 1.5},
  ),
)
```

After:

```dart
Vmap(
  camera: const VmapCamera(center: erbil, zoom: 12, pitch: 70),
  limits: const VmapLimits(maxPitch: 85),
  style: const VmapStyle.url(
    liberty,
    terrain: VmapTerrain.terrarium(elevation, exaggeration: 1.5),
  ),
)
```

### 9. Keep a region for offline use

Before:

```dart
// The map must be on screen, with this controller, and its style loaded.
final map = Vmap(
  controller: controller,
  network: VmapNetworkOptions(cacheDirectory: directory),
);
final result = await controller.downloadRegion(
  oldTown,
  minZoom: 10,
  maxZoom: 16,
  onProgress: (done, total) => show('$done of $total'),
);
if (result.failed > 0) show('${result.failed} tiles are missing');
```

After:

```dart
// No map needs to be on screen.
final config = VmapConfig(cache: VmapCache(directory, maxBytes: 200 << 20));
final offline = VmapOffline(config);
const region = VmapRegion(
  'old-town',
  style: VmapStyle.url(liberty),
  bounds: oldTown,
  minZoom: 10,
  maxZoom: 16,
);
await for (final p in offline.download(region)) {
  show('${p.done} of ${p.total}, ${p.failed} failed');
}
final kept = await offline.regions();
await offline.delete('old-town');
```

### 10. Show loading and errors

`statusBuilder` covers the map while it has nothing to draw, and a failed style is retried.

Before:

```dart
Vmap(
  loadingBuilder: (context) =>
      const Center(child: CircularProgressIndicator()),
  onError: (error) => show('${error.kind} ${error.url}: ${error.cause}'),
  // A style that failed is not asked for again. The app has to:
  // controller.engine!.reload();
)
```

After:

```dart
Vmap(
  controller: controller,
  statusBuilder: (context, status) => status.error == null
      ? const Center(child: CircularProgressIndicator())
      : TextButton(
          onPressed: controller.retry,
          child: Text(status.willRetry ? 'Trying again' : 'Try again'),
        ),
  onError: show,
)
```

### What breaks, and how an app moves

| Today | 1.0 |
| --- | --- |
| `initialCamera` | `camera`, or `bounds` |
| `overlay: VmapOverlay(sources, layers)` | `data: [VmapData.json(sources: ..., layers: ...)]`, or typed data |
| `overlay.terrain`, `overlay.images` | `VmapStyle(terrain: ..., images: ...)` |
| `styleEdits: [VmapStyleEdit...]` | `VmapStyle(edits: [VmapEdit...])` |
| `nameKeys: ['name:en', 'name']` | `languages: ['en']`; the local name always comes last |
| `featureStates`, `tappableLayers`, `onFeatureTap` | `states` and `onTap` on the data; `onFeatureTap` stays for the base map |
| `network`, `rendering`, `fonts` | `config: VmapConfig(...)` |
| `minZoom`, `maxZoom`, `maxPitch` | `limits: VmapLimits(...)` |
| `VmapMarker(name, width, height, alignment)` | `label` and `anchor`; the size is measured. `Alignment.topCenter` becomes `Alignment.bottomCenter`, the point of the widget that touches the place |
| `flyTo(camera.copyWith(...))` | `flyTo(center: ..., zoom: ...)`, answering whether it arrived |
| `VmapBounds(southWest, northEast)` | Named edges, `VmapBounds.around` stays; a west greater than east crosses the 180th meridian |
| `controller.downloadRegion` | `VmapOffline(config).download(region)` |
| `loadingBuilder` | `statusBuilder` |
| `gestures.dart`, `engine_owner.dart` | `host.dart` |

The marker's anchor is the one change the compiler could miss, so the
parameter gets a new name. Two releases make the move bearable: the first
adds the new names and deprecates the old ones, with `dart fix` data for the
renames; the second removes them. `VmapData.json` lets an app move its
overlay without rewriting its layers. Typed layers and user location can come
later without breaking anything.

Costs and risks (judged): measuring a marker's size means labels learn it one
frame late. Named regions need an index beside the cache and a rule for tiles
two regions share. Taps on data must keep the style's order when layers
overlap. `VmapStyle` with edits inside must still tell a change of paint from
a new style, or each edit would reload the map.

## Order of work

| Step | Files | Accepted when | Size |
| --- | --- | --- | --- |
| 1. Defects 1 to 4, 6, 7 and 9 | `platform/io.dart`, `tiles/worker.dart`, `style/`, `camera/bounds.dart`, `engine.dart` | Each has a test that fails today | small |
| 2. README corrected, samples compiled in CI | `README.md`, `doc/guides/`, `.github/` | CI fails on a broken sample | small |
| 3. Accessible markers, markers on raised ground | `widget/` | Semantics test; marker and label agree within a pixel | medium |
| 4. New option shape, old names deprecated | `widget/`, `options.dart`, `style/style.dart`, adapter | The ten tasks run; 0.31 apps still build | large |
| 5. Offline regions | `tiles/offline.dart`, new `offline/` | A region with terrain shows after a restart without a network | medium |
| 6. Typed data, generated from the spec | new `data/` | Each type draws as its JSON does | large |
| 7. Location, limits, camera reasons, compass, scale bar | `widget/`, new `controls/` | One page each in the example | medium |

Step 1 goes first. After it, 2, 3 and 5 share no files and can run side by
side. Step 4 follows 3, since both change `widget/`, and 6 and 7 follow 4.

## Not checked

- The default style with OpenFreeMap's tiles: the host is not reachable here.
- Phones, macOS, Windows, Safari and Firefox.
- App size on Android and iOS, and start-up on a real device.
- Speed with many markers or large GeoJSON updates.
- mapbox_maps_flutter, google_maps_flutter, maplibre_gl and flutter_map were
  read about, not run. maplibre 0.5.0 was built for its size, and its
  drawing was not judged.
