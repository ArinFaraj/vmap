# Moving to the new names

This release groups what a map takes by how long it lasts. An app written for
0.31 builds and runs as it did, with deprecation notes; the old names go in
the release after. Run this first, which does the simple ones:

```sh
dart fix --apply
```

It renames `VmapOverlay`, `overlay`, `minZoom`, `maxZoom`, `maxPitch` and the
engine's `text`. The rest is by hand.

| Old | New |
| --- | --- |
| `overlay: VmapOverlay(...)` | `data: [VmapData.json(...)]`; several may be given, and each has its own `onTap` |
| `overlay: maybe` | `data: [?maybe]` |
| `styleEdits: [...]` | `style: VmapStyle.url(..., edits: [...])`, or `style.copyWith(edits: [...])` |
| `nameKeys: ['name:en', 'name']` | `languages: ['en']` |
| `minZoom`, `maxZoom`, `maxPitch` | `limits: VmapLimits(...)`, which also takes the `bounds` the map stays in |
| `network: VmapNetworkOptions(cacheDirectory: dir)` | `config: VmapConfig(cache: VmapCache(dir))` |
| `VmapNetworkOptions(userAgent:, headers:, workers:, spritePixelRatio:)` | the same names on `VmapConfig` |
| `rendering:`, `fonts:` | `config: VmapConfig(rendering: ..., fonts: ...)` |
| `loadingBuilder: (context) => ...` | `statusBuilder: (context, status) => ...` |
| `GestureDetector` as a marker's child | the marker's `onTap` |
| `VmapEngine(text: ...)`, `engine.text` | `textStyle` |
| `engine.overlay = o`, `engine.edits = e` | `engine.data = [o]`, `engine.style = style.copyWith(edits: e)` |
| `package:vmap/gestures.dart`, `package:vmap/engine_owner.dart` | `package:vmap/host.dart` |
| `VmapLayer(options: VmapEngineOptions(style: s))` | `VmapLayer(style: s)`, with the other parameters beside it |
| `controller.downloadRegion(bounds, minZoom:, maxZoom:)` | `VmapOffline(config).download(VmapRegion(name:, bounds:, maxZoom:))`, which needs no map and keeps terrain, sprites and glyphs too |

`VmapData.json` stays for whole sources and layers. For objects of the app's
own there is a shorter way, which also costs less to update:

| JSON | Typed |
| --- | --- |
| a GeoJSON source of points, with its layers | `VmapData.points(id, items, at: ..., layers: [VmapCircleLayer(...)])` |
| lines, polygons | `VmapData.lines(..., along: ...)`, `VmapData.areas(..., outline: ...)`, or `VmapData.path(id, places)` for one line |
| a GeoJSON document you already have | `VmapData.geoJson(id, document, layers: [...])` |
| `'cluster': true`, two layers for clusters and a tap that zooms | `clusters: VmapClusters()` |
| `featureStates` and `['feature-state', 'picked']` | `states: {id: {'picked'}}` and `VmapValue.when('picked', yes: ..., no: ...)` |
| `['interpolate', ['linear'], ['zoom'], ...]` | `VmapValue.zoom([(10, 3), (16, 9)])` |

A list of items is read again only when it is another list: give a new list
rather than change the old one.

A new name wins where both it and the old one are set. What only the old one
sets still counts.

## What behaves differently

- **The cache has a size.** It keeps 256 MB and drops what was used longest
  ago. `VmapCache(dir, maxBytes: null)` keeps everything, as before.
  What `downloadRegion` fetched stays.
- **A map's sources share its workers.** `VmapConfig.workers` counts the
  isolates of the whole map, not of each source.
- **A new `config` takes effect.** The map starts afresh with it. A changed
  `network`, `rendering` or `fonts` was ignored.
- **Camera moves answer.** `flyTo`, `easeTo` and `fitBounds` return a
  `Future<bool>`, false when the move did not arrive.
- **Mistakes are heard.** A misspelt property, a layer without its source or
  an edit of a layer that is not there reaches `onError`, once, and is printed
  in debug builds. Only the app's own data and edits are checked, not the
  style.
- **Names are in the app's language** in the built in style, where the tiles
  have one, and local elsewhere. They were all local.
  `VmapStyle.builtIn(languages: [])` keeps them so, and
  `VmapStyle.dark.copyWith(languages: [])` in the dark. An app that gives
  Flutter no `supportedLocales` counts as English, so give it those or the map
  its `languages`. Styles by address or as JSON, the app's own data and maps
  that give `languages` are as they were.
- **Markers stand on raised ground** and on the globe. One behind a hill is
  drawn faintly, one on the far side of the globe is not.
- **The map opens within its limits.** An `initialCamera` past `minZoom`,
  `maxZoom` or `maxPitch` jumped to them at the first touch.
- **The system's settings count.** Labels grow with the text size, up to 1.5
  times: `VmapLabelOptions(maxTextScale: 1)` keeps them as they were. With
  reduced motion on, flights are jumps.
- **Each marker is a node for screen readers,** spoken by its `name`.
