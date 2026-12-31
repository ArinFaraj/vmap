<p align="center">
  <img src="doc/screenshots/hero.webp" alt="Lower Manhattan drawn by vmap, tilted to 72 degrees, its towers standing to the far edge of the view under the sky">
</p>

<h1 align="center">vmap</h1>

<p align="center">
  <b>Maps for Flutter, drawn on the GPU.</b><br>
  MapLibre styles, 3D buildings, terrain and the globe.<br>
  Android, iOS, macOS, Windows, Linux and the web.
</p>

<p align="center">
  <a href="https://pub.dev/packages/vmap"><img src="https://img.shields.io/pub/v/vmap.svg" alt="vmap on pub.dev"></a>
  <a href="https://github.com/ArinFaraj/vmap/actions/workflows/ci.yml"><img src="https://github.com/ArinFaraj/vmap/actions/workflows/ci.yml/badge.svg?branch=main" alt="CI"></a>
  <a href="https://github.com/ArinFaraj/vmap/actions/workflows/render-suite.yml"><img src="https://github.com/ArinFaraj/vmap/actions/workflows/render-suite.yml/badge.svg?branch=main" alt="MapLibre render tests"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue.svg" alt="MIT license"></a>
</p>

<p align="center">
  <a href="https://arinfaraj.github.io/vmap/"><b>Try the live demo</b></a> |
  <a href="https://arinfaraj.github.io/vmap/compare/compare.html">Side by side with MapLibre GL JS</a> |
  <a href="#get-started">Get started</a> |
  <a href="doc/guides/README.md">Guides</a> |
  <a href="https://pub.dev/documentation/vmap/latest/">API reference</a> |
  <a href="example/lib/main.dart">Example app</a> |
  <a href="CHANGELOG.md">Changelog</a>
</p>

<p align="center">
  <img src="doc/screenshots/globe.webp" alt="The globe, with country names in their own scripts" width="32%">
  <img src="doc/screenshots/terrain.webp" alt="The Matterhorn raised from elevation tiles, the map draped over it" width="32%">
  <img src="doc/screenshots/erbil.webp" alt="Erbil's citadel in 3D, with Kurdish and Arabic names" width="32%">
  <br>
  <sub>The globe at low zooms. Terrain with the map draped over it. Kurdish and Arabic, shaped and joined.</sub>
</p>

---

- **MapLibre styles.** vmap passes 1,537 of the 1,778 render tests of
  MapLibre GL JS 6.23.1 that apply to it, 86%, and draws real styles within
  a few percent of MapLibre GL JS.
- **3D.** Buildings with depth that stand to the far edge of a tilted view,
  terrain draped with the map, sky and fog, the globe, and tilt up to 85
  degrees.
- **Labels that read right.** Arabic, Kurdish and Syriac are shaped
  correctly, and labels are placed as MapLibre places them, steady while the
  map moves.
- **Dart all the way down.** One widget, with no native map SDK under it and
  no platform channels. Markers are widgets, and gestures cover touch,
  mouse, trackpad and keyboard.
- **Your data.** Your own objects or GeoJSON as points, lines, areas,
  clusters and heatmaps, and taps that give back the object that was hit.
- **Offline.** A disk cache, regions downloaded ahead, and PMTiles archives.

## Contents

- [Get started](#get-started), and the [guides](doc/guides/README.md)
- The map: [Styles](#styles), [The camera](#the-camera),
  [Gestures](#gestures), [3D, terrain and the globe](#3d-terrain-and-the-globe),
  [Your own 3D](#your-own-3d), [Rendering options](#rendering-options)
- What is on it: [Taps and features](#taps-and-features),
  [Markers](#markers), [Compass, scale and location](#compass-scale-and-location),
  [Your own data](#your-own-data),
  [Labels and languages](#labels-and-languages)
- Around it: [Offline](#offline),
  [Loading, events and errors](#loading-events-and-errors),
  [The web](#the-web), [flutter_map](#flutter_map)
- The project: [Platforms](#platforms), [How it is tested](#how-it-is-tested),
  [Status and roadmap](#status-and-roadmap),
  [Working on vmap](#working-on-vmap), [License](#license)

## Get started

**1. Add the package.** vmap needs Flutter 3.47.1 or newer.

```bash
flutter pub add vmap
```

**2. Switch Flutter GPU on.** It is the API vmap draws with, and Flutter
leaves it off. Android and the web need nothing: vmap's own Android manifest
switches it on and asks for the internet. Elsewhere it takes a line or two:

| Platform | File | Add |
| --- | --- | --- |
| iOS, macOS | `ios/Runner/Info.plist`, `macos/Runner/Info.plist` | `<key>FLTEnableFlutterGPU</key><true/>` |
| macOS, to load tiles | `macos/Runner/DebugProfile.entitlements` and `Release.entitlements` | `<key>com.apple.security.network.client</key><true/>` |
| Windows | `windows/runner/main.cpp`, after `flutter::DartProject project(...)` | `project.set_enable_flutter_gpu(true);` |
| Linux | `linux/runner/my_application.cc`, after `fl_dart_project_new()` | `fl_dart_project_set_enable_flutter_gpu(project, TRUE);` |

When it is off, debug builds say which switch is missing, `onError` hears a
`VmapErrorKind.gpu` error, and the map draws with the canvas.

**3. Show a map.** This is a whole `lib/main.dart`:

```dart
import 'package:material_ui/material_ui.dart';
import 'package:vmap/vmap.dart';

void main() => runApp(
  const MaterialApp(
    home: Vmap(
      initialCamera: VmapCamera(center: LatLng(36.19, 44.01), zoom: 14),
    ),
  ),
);
```

It draws vmap's built in style over [OpenFreeMap](https://openfreemap.org)
tiles, which need no key, with gestures and the tiles' credit in the corner.

**4. Go on from there.** Each guide opens with a program to paste and run, and
the [example app](example/lib/main.dart) has them side by side:
[markers](doc/guides/markers.md) |
[your own points](doc/guides/points.md) |
[lines and areas](doc/guides/lines-and-areas.md) |
[taps and highlights](doc/guides/taps.md) |
[the camera](doc/guides/camera.md) |
[location and controls](doc/guides/location.md) |
[for everyone](doc/guides/access.md) |
[look and language](doc/guides/look.md) |
[3D and terrain](doc/guides/terrain.md) |
[your own 3D](doc/guides/own-3d.md) |
[offline](doc/guides/offline.md) |
[loading and errors](doc/guides/errors.md) |
[testing](doc/guides/testing.md) |
[the web](doc/guides/web.md) |
[flutter_map](doc/guides/flutter-map.md)

What a map takes is grouped by how long it lasts:

| Parameter | What it says | A new value |
| --- | --- | --- |
| `config: VmapConfig(...)` | what the map is made with: disk cache, user agent, headers, renderer, fonts | starts the map afresh |
| `initialCamera`, `initialBounds` | where it opens, unless a `controller` says | does nothing |
| `style: VmapStyle...` | the base map, its languages, hills and edits | is drawn, keeping what still fits |
| `data: [VmapData...]`, `markers`, `featureStates` | what the app puts on it | is drawn, the old staying until the new is ready |
| `limits: VmapLimits(...)`, `gestures`, `labels`, `textStyle`, `pins` | how it behaves | applies at once |

Everything is compared by content, so writing it in `build` is fine. An app
written for 0.31 builds as it is, with deprecation notes:
[doc/migrating.md](doc/migrating.md) says what to write instead.

## Styles

```dart
Vmap(style: VmapStyle.light)   // the default, built in
Vmap(style: VmapStyle.dark)    // built in
Vmap(style: VmapStyle.url('https://tiles.openfreemap.org/styles/liberty'))
Vmap(style: VmapStyle.json(document))
```

<p align="center">
  <img src="doc/screenshots/builtin.webp" alt="Erbil in the built in light style, with Kurdish street names" width="49%">
  <img src="doc/screenshots/dark.webp" alt="The same view in the built in dark style" width="49%">
  <br>
  <sub><code>VmapStyle.light</code> and <code>VmapStyle.dark</code> over Erbil.</sub>
</p>

The style decides the look and where the tiles come from. Styles are
compared by content, so building one in `build` is fine.
[doc/style-support.md](doc/style-support.md) lists every source, layer,
property and expression vmap reads from a style.

The built in styles stand their buildings up as the map tilts. They can shade
the hills and raise the ground too, which is off unless asked for, as it takes
tiles of heights from a second server and more memory:

```dart
Vmap(style: const VmapStyle.builtIn(hills: VmapHills()))
```

`VmapHills(tiles: ...)` names another source of heights, `raised: false`
only shades them, and `exaggeration` sets how high they stand.

Change single layers without writing the style out again, by layer `id`:

```dart
Vmap(
  style: VmapStyle.url(
    'https://tiles.openfreemap.org/styles/liberty',
    edits: [
      const VmapStyleEdit.paint('water', 'fill-color', Color(0xFF2A6FDB)),
      const VmapStyleEdit.visible('building', false),
      const VmapStyleEdit.filter('poi_r1', ['==', 'class', 'hospital']),
      VmapStyleEdit.zoomRange('road_minor', min: 14),
    ],
  ),
)
```

These are MapLibre's `setPaintProperty`, `setLayoutProperty`, `setFilter`
and `setLayerZoomRange`. A paint change animates as the style's transitions
say; the others rebuild the tiles behind what is on screen. The guide
[Look and language](doc/guides/look.md) lists the layers of the built in style.

## The camera

A `VmapController` moves the map and reads where it looks.

```dart
final controller = VmapController(
  const VmapCamera(center: LatLng(36.19, 44.01), zoom: 14),
);

Vmap(controller: controller)

controller.flyTo(const VmapCamera(center: LatLng(35.56, 45.44), zoom: 15, pitch: 55));
controller.easeTo(controller.camera.copyWith(bearing: 90));
controller.fitBounds(VmapBounds.around(places), padding: const EdgeInsets.all(40));
controller.camera = camera; // jump
```

A controller made without a camera opens where the map's `initialCamera` or
`initialBounds` says. Each move answers whether it arrived:
`await controller.flyTo(...)` is false when a touch or another move took over.

`limits` says where the camera may go, by a gesture or from code:

```dart
Vmap(limits: VmapLimits(minZoom: 6, maxZoom: 18, bounds: area))
```

`onCameraMoveStarted` says who moves the map, the user or the app, which is
how an app that follows a position knows when to stop.

Zooms are MapLibre's: the world is 512 pixels wide at zoom 0. `flyTo`
follows MapLibre's path, rising over long distances, and a released gesture
or an interrupted animation keeps its speed. `VmapCamera.padding` keeps part
of the map free, under a bottom sheet for example. `toScreen` and
`toLatLng` convert between places and points on the map, and `follow` keeps
the map on something that moves: see [The camera](doc/guides/camera.md). To draw
many places of your own over the map in every frame, `toScreenAll` converts them
all at once.

## Gestures

| Input | What it does |
| --- | --- |
| Touch | One finger pans. Two pinch to zoom and twist to turn, and tilt when dragged up or down together. A double tap zooms in, a two finger tap zooms out, and a double tap held and dragged zooms. |
| Mouse | The wheel zooms about the pointer. A double click zooms in, and with shift, out. A right drag or a control drag turns and tilts. A shift drag zooms to the box it draws. |
| Trackpad | In a browser, as on MapLibre GL JS maps: two fingers sliding up or down zoom, as does a pinch. In an app, two fingers slide the map, a pinch zooms about the fingers, and a twist turns it. |
| Keyboard | Once the map has focus: the arrows pan, shift with them turns and tilts, and `+` and `-` zoom a level, two with shift. Tab goes on to the markers. |

`gestures` switches them off one by one, by MapLibre GL JS's handler
names, with flutter_map's two flags for turning and tilting on top:

```dart
Vmap(
  gestures: const VmapGestureOptions(
    rotate: false, // nothing turns the map
    boxZoom: false,
    scrollZoom: false,
    wheelZoomRate: 1 / 300,
  ),
)
```

<details>
<summary>Every gesture option, and its name in MapLibre GL JS</summary>

| Option | MapLibre GL JS | What it switches |
| --- | --- | --- |
| `dragPan` | `dragPan` | one finger, a mouse drag, two fingers sliding in an app |
| `scrollZoom` | `scrollZoom` | the mouse wheel, and in a browser two fingers on a trackpad |
| `boxZoom` | `boxZoom` | a shift drag zooming to a box |
| `dragRotate`, `pitchWithRotate` | `dragRotate`, `pitchWithRotate` | a right or control drag turning, and tilting |
| `keyboard` | `keyboard` | the arrows, `+` and `-` |
| `doubleClickZoom` | `doubleClickZoom` | double tap and click, and a two finger tap |
| `touchZoomRotate` | `touchZoomRotate` | two finger pinch and twist |
| `touchPitch` | `touchPitch` | two fingers dragged up or down |
| `rotate`, `pitch` | (flutter_map's `rotate` flag) | any turn, any tilt |
| `inertia` | the drag handlers' inertia | the glide after a release |

</details>

`VmapGestureOptions.none` leaves only code moving the map; taps and long
presses are still reported. Hosts that draw vmap's camera some other way
use the same recognizer from `package:vmap/host.dart`, as the
flutter_map adapter does.

## 3D, terrain and the globe

Styles with `fill-extrusion` layers stand their buildings up when the map is
tilted. `VmapLimits.maxPitch` is 60 degrees unless you raise it, to 85 at most; past
about 60 the horizon shows, and the style's `sky` draws the sky and fog
beyond it.

```dart
Vmap(
  limits: const VmapLimits(maxPitch: 85),
  style: const VmapStyle.url(
    'https://tiles.openfreemap.org/styles/liberty',
    hills: VmapHills(),
  ),
)
```

`hills` raises the ground under any style. A style's own `terrain` does too,
or that of a `VmapData.json`. Markers and labels stand on the raised ground.

A style with `"projection": {"type": "globe"}` draws the globe at low zooms
and the flat map up close, both with raised ground if the style has it.

A `VmapSpotlight` lights the buildings ahead of a place, sinks the ones that
would hide it, and can send a ring out from it that lifts what it passes. It
can change with every frame, as no tile is built again for it:

```dart
controller.spotlight = VmapSpotlight(
  point: place,
  bearing: 60,
  roof: const Color(0xFFFFD166),
  wall: const Color(0xFFE09F3E),
  ground: const Color(0x80FFD166),
);
```

The canvas renderer draws none.

## Your own 3D

A `VmapCustomLayer` draws with Flutter GPU in the map's own pass, so buildings
and hills hide what it draws and it hides them:

```dart
import 'package:vmap/custom_layer.dart';
import 'package:vmap/vmap.dart';

class Tower extends VmapCustomLayer {
  static const place = LatLng(48.8622, 2.3368);

  @override
  Future<void> load() async {
    // Make pipelines and buffers.
  }

  @override
  void draw(VmapCustomFrame frame, RenderPass pass) {
    final toClip = frame.matrixAt(place);
    if (toClip == null) return;
    // Bind and draw, in metres around the place.
  }
}
```

Keep one in a `State` and give it to the map with `customLayers: [tower]`. It
lies over the buildings and under the labels, or under a style layer with
`before:`, and `repaint:` takes an animation that moves it. The same layer draws
on phones, desktops and the web. The canvas renderer cannot draw it, and tells
`onError` so.
The guide [Your own 3D](doc/guides/own-3d.md) builds a whole one.

`package:vmap/moving.dart` has two that are ready: `VmapRoute` shows a route
with its progress, and `VmapFleet` thousands of vehicles that glide between
their positions. See
[Routes and moving things](doc/guides/moving.md).

[vmap_scene](vmap_scene), in this repository and not on pub.dev yet, puts glTF
models on the map and plays their animations.

## Rendering options

```dart
Vmap(
  config: const VmapConfig(
    rendering: VmapRenderOptions(
      renderer: VmapRenderer.canvas,
      farBuildings: false,
    ),
  ),
)
```

| Option | Default | What it does |
| --- | --- | --- |
| `renderer` | `VmapRenderer.gpu` | `canvas` draws with Flutter's canvas, which runs everywhere: a tilted map with its buildings, and no terrain or globe. The GPU renderer hands the map to it by itself where Flutter GPU does not run. |
| `antialias` | `true` | Smooths the edges of buildings, raised ground and the globe. The web never smooths them this way. |
| `effects` | `VmapEffects.auto` | How much of the built in styles' light is drawn: `full` with cast shadows, about 40 MB of GPU memory while buildings stand, `reduced` without them. `auto` starts full and changes to reduced when the GPU falls behind. |
| `glyphs` | `VmapGlyphs.style` | Where the letters of labels come from: the style's glyph ranges, or the app's fonts for every label with `VmapGlyphs.fonts`. |
| `maxCachedTiles` | `56` | The fewest tiles kept in memory per source beyond those on screen. |
| `farBuildings` | `true` | In a view tilted past 60 degrees, buildings stand farther from the camera than MapLibre draws them, and sink into the ground before they end. Off, they end at the edge of a tile, where MapLibre's do. |
| `tileFade` | `200 ms` | How long the map takes to fade from the tiles it shows to the ones that take their place. `Duration.zero` shows each tile the moment it is ready. The canvas and raised ground do not fade. |
| `keepOverview` | `false` | Loads a few coarse vector tiles over the view once its own are here, and keeps them, so a fast zoom out or a long fling shows a coarse map until the tiles there come, not the background. It costs about five more tiles for each source, more where the view crosses their edges. |

## Taps and features

```dart
Vmap(
  onTap: (point) => print('tapped $point'),
  onFeatureTap: (feature, point) {
    print('${feature.properties['name']} in ${feature.layers.first}');
  },
  tappableLayers: const ['poi', 'my-route'], // optional
)
```

`onFeatureTap` gets the topmost feature under a tap: a road, a place, a
building, or one of your own. Each feature has its properties, its source,
the style layers that draw it, and its geometry. `tappableLayers` limits it
to some layers, as MapLibre's `map.on('click', layerId)` does.

For everything at a point, or in an area, ask the controller:

```dart
final here = await controller.featuresAt(point);
final inView = await controller.featuresIn(area, layers: ['poi']);
```

To light up a feature, give it state, which only repaints. The guide
[Taps and highlights](doc/guides/taps.md) does so for the buildings of the base
map and for data of your own.

## Markers

Markers are widgets at places. Map labels keep out of their way, and a
marker's `name` is written beside it when there is room.

```dart
Vmap(
  markers: [
    VmapMarker(
      point: const LatLng(36.18946, 44.00970),
      name: 'Machko Chaikhana',
      width: 32,
      height: 32,
      alignment: Alignment.topCenter, // the box sits above the point
      onTap: () => print('the cafe'),
      child: const Icon(Icons.location_on, size: 32),
    ),
    const VmapMarker.fitted( // as large as its child
      point: LatLng(36.19114, 44.00921),
      child: Card(child: Text('Citadel')),
    ),
  ],
)
```

A tap on a marker belongs to the marker and does not reach the map's
`onTap`. Screen readers find each marker by its `name`. One behind a hill
shows as a trace.

`pins: VmapPins.standard` draws the style's places of interest as round
pins instead of its small icons. It uses Material icons, so the app needs
`uses-material-design: true`.

## Compass, scale and location

Controls lie over the map in a `Stack`, where you place them, and share its
controller:

```dart
Stack(
  children: [
    Vmap(controller: controller),
    VmapUserLocation(controller, positions: positions),
    PositionedDirectional(top: 12, end: 12, child: VmapCompass(controller)),
    PositionedDirectional(top: 68, end: 10, child: VmapZoomButtons(controller)),
    PositionedDirectional(bottom: 12, start: 12, child: VmapScaleBar(controller)),
  ],
)
```

`positions` is a stream of `VmapPosition`s from your location plugin, so vmap
brings none and asks for no permission. With `follow` the map keeps the user in
the middle, and the way they face up, until it is moved away. Their colours
follow the map from day to night, or a `VmapControlLook` of your own.

## Your own data

`data` draws your own objects over the style, or under one of its layers, and
gives back the one that was tapped:

```dart
Vmap(
  data: [
    VmapData.points(
      'shops',
      shops,
      at: (shop) => shop.place,
      idOf: (shop) => shop.id,
      clusters: const VmapClusters(),
      layers: const [
        VmapCircleLayer(
          radius: VmapValue.zoom([(10, 4), (16, 10)]),
          color: VmapValue.when('picked', yes: Colors.red, no: Colors.blue),
        ),
      ],
      states: {
        ?picked?.id: const {'picked'},
      },
      onTap: (shop, _) => print(shop.name),
    ),
    VmapData.path('route', places),
  ],
)
```

| Write | For |
| --- | --- |
| `VmapData.points`, `lines`, `areas` | a list of your own objects |
| `VmapData.path` | one line, such as a route |
| `VmapData.geoJson` | a GeoJSON document, or the address of one |
| `VmapData.json` | sources and layers as a MapLibre style writes them, for all the style spec allows |

- `onTap` gets the taps on these layers, before the map's own `onFeatureTap`
  and `onTap`, which do not hear of them. A tap on a cluster zooms to where it
  comes apart.
- To move or add things give another list, not the old one changed. What was
  there stays up until the new is ready, so a moving dot does not blink.
- A mistake, such as a misspelt property or a source that does not exist, is
  told to `onError` once, with the `layer` and `source` it is in.

The guides are [Your own points](doc/guides/points.md) and
[Lines and areas](doc/guides/lines-and-areas.md).

## Labels and languages

```dart
Vmap(
  style: const VmapStyle.builtIn(languages: ['ckb', 'en']),
  textStyle: const VmapTextStyle(fontFamily: 'Inter'),
)
```

The built in style writes names in the app's language where the tiles have one.
`languages` picks others: the first a place has a name in, or else its local
name; an empty list keeps all names local. Letters come from the
style's glyph ranges, as MapLibre draws them, and from fonts for what the
ranges cannot shape, such as the Kurdish letters ڵ and ێ. Scripts neither has,
and those whose letters join or change places, such as Devanagari and Khmer,
are drawn with the device's own fonts.
`VmapRenderOptions(glyphs: VmapGlyphs.fonts)` draws every label from fonts.

vmap ships Vazirmatn and Noto Sans Syriac Eastern (300 KB together), so
Arabic script and Syriac work with no setup. They are loaded once a name needs
them, so a page whose names the style's glyphs can write never downloads them.
Text drawn from fonts goes through vmap's own OpenType shaper, written in Dart
and tested against HarfBuzz glyph for glyph: joining forms, ligatures, kerning,
mark placement, variable weights, and right-to-left text in the Unicode
bidirectional order. Fonts need TrueType outlines (`.ttf`). Indic and Southeast
Asian scripts, which need their letters reordered, are left to the device's
fonts.

`labels: VmapLabelOptions(...)` hides every label, keeps road names off
bends, or lets the labels of different sources overlap. Labels grow with the
text size set for the system, up to `maxTextScale`, 1.5 unless you say
otherwise. The guide [For everyone](doc/guides/access.md) says what else the map
does for screen readers, the keyboard and right-to-left apps.

## Offline

```dart
final folder = await getApplicationSupportDirectory(); // from path_provider
final config = VmapConfig(cache: VmapCache('${folder.path}/vmap'));

Vmap(config: config, style: VmapStyle.light)

final offline = VmapOffline(config);
final region = VmapRegion(
  name: 'erbil',
  style: VmapStyle.light, // the same as the map's
  bounds: VmapBounds(const LatLng(36.10, 43.90), const LatLng(36.30, 44.15)),
  maxZoom: 16,
);
await for (final p in offline.download(region)) {
  print('${(p.fraction * 100).round()}%');
}
```

With a cache, tiles, styles, sprites and the glyph ranges labels were written
with are kept between runs, and the next start draws from disk at once while
it checks the server for the style and its sprites. It holds 256 MB unless
`maxBytes` says otherwise; what was used longest ago goes first.

A region is a part of the map kept until you delete it, whatever the cache
drops: every tile of the style and of your `data` from the whole world down
to `maxZoom`, the heights of its terrain, the style, its sprites and the
glyphs its names are written in. A region is of one style, so give it the
map's. It needs no map on screen, and a map with
the same config draws from it by itself, also from a new start without a
network. Errors of a download come through its stream. Manage the regions of a
directory from one isolate. `count` tells how many tiles a region takes, `regions` lists them,
and `delete` leaves what another region needs. A download that was stopped
goes on where it was when asked for again; `refresh` fetches everything anew.
The count grows fourfold with each zoom, so check the terms of your tile
server first. An area over the 180th meridian has a west greater than its
east. Give a directory for the app's own files, as the system may empty one
for caches. A browser keeps no regions: `VmapOffline.supported` is false
there.

A source whose address starts with `pmtiles://` is read from a
[PMTiles](https://docs.protomaps.com/pmtiles/) archive, on a server that
answers range requests or on the device. `VmapConfig` also sets the
user agent and headers sent with every request, for servers that want a key.
The guide [Offline](doc/guides/offline.md) has a whole page that downloads.

## Loading, events and errors

```dart
Vmap(
  statusBuilder: (context, status) => Center(
    child: status.error == null
        ? const CircularProgressIndicator()
        : TextButton(
            onPressed: controller.retry,
            child: const Text('The map did not load. Try again'),
          ),
  ),
  onStyleLoaded: () {},
  onCameraMove: (camera) {},
  onCameraIdle: (camera) {},
  onIdle: () {},
  onError: (error) => debugPrint('$error'),
)
```

The status builder covers the map until it first draws tiles, and hears what
is in the way. `onError` hears every style, tile, sprite, font or GPU
failure; `willRetry` says whether the map asks again by itself. The guide
[Loading and errors](doc/guides/errors.md) also says where to look when a map
shows the wrong thing.

When the system asks for less motion, camera flights are jumps and a released
gesture does not glide.

## The web

Build with WebAssembly, and serve Flutter's engine from your own host:

```bash
flutter build web --wasm --no-web-resources-cdn
```

The WebAssembly build draws on a thread of its own, which leaves the page's
thread to the map. That thread needs the page served cross-origin isolated:

```
Cross-Origin-Opener-Policy: same-origin
Cross-Origin-Embedder-Policy: require-corp
```

Browsers without WebAssembly garbage collection get the JavaScript build,
which draws the map too. Tiles are built in a web worker vmap ships. There
is no disk cache in a browser, and a PMTiles archive has to be at an
`https://` address.

The first full picture of a flat Paris on a Mac takes 400 ms in Chrome, 648 in
Firefox and 601 in WebKit. MapLibre GL JS takes 420, 677 and 326, so vmap is
slower in WebKit, where Flutter runs its JavaScript build.

An app whose first view is known can have its tiles built while Flutter is
still loading. This is optional. In `web/index.html`, before Flutter's own
script:

```html
<script src="assets/packages/vmap/assets/vmap_start.js"></script>
<script>
  vmapStart({
    style: 'https://tiles.openfreemap.org/styles/liberty',
    lat: 36.1912, lng: 44.0092, zoom: 14,
  });
</script>
```

With it the picture above takes 349, 483 and 481 ms.

It also takes `bearing`, `pitch`, the map's `width` and `height` when it
does not fill the window, and `workers` when `VmapConfig` asks for
other than two. `style` is an address or a style document, the same the map
is given; the built in styles gain nothing from it yet. When the map opens
on another view or style it loads as it does without the script. Its workers
run while Flutter starts, so on a device with few cores it can cost time:
measure your page with and without it.

The browser learns of Flutter's own files one after another. Named in the
page's `<head>` they load at once, which shows the map about 45 ms sooner where
an answer takes 40 ms:

```html
<link rel="preload" as="fetch" crossorigin href="main.dart.wasm">
<link rel="preload" as="fetch" crossorigin href="canvaskit/skwasm.wasm">
<link rel="modulepreload" href="main.dart.mjs">
```

A browser that gets the JavaScript build loads them for nothing, so leave them
out where many visitors use one.

In Chrome a map that nothing follows, neither markers nor a widget that asks
where a place is, moves without a frame of Flutter's and shows its canvas in
the page as it is. That is the cheapest map there is. Every layer of widgets
over a map costs a canvas of the page's size, 16 MB at 2560 by 1600 pixels, so
one row of buttons costs as much as one button.

## flutter_map

Apps already on [flutter_map](https://pub.dev/packages/flutter_map) can
draw vmap's maps in it with the
[vmap_flutter_map](https://github.com/ArinFaraj/vmap/tree/main/vmap_flutter_map)
package: a layer that goes where a `TileLayer` would, markers whose names
the map writes, and vmap's gestures. flutter_map does not tilt, so there is
no 3D there. It lives in this repository and is not on pub.dev yet; the guide
[flutter_map](doc/guides/flutter-map.md) says how to take it from there.

## Platforms

| Platform | Draws with | Seen running on |
| --- | --- | --- |
| Android 10 and newer | Impeller on Vulkan, or OpenGL ES where Vulkan is missing | a phone on each, and the emulator |
| iOS | Impeller on Metal | an iPhone 13 Pro, and the simulator |
| macOS | Impeller on Metal | a Mac, where most of vmap is developed |
| Windows, Linux | Impeller | CI, which draws a map without a real GPU |
| Web | WebGL2 | Chrome and Safari; Firefox and WebKitGTK by `tool/browsers.sh` |

vmap draws with [Flutter GPU](https://github.com/flutter/flutter/blob/main/docs/engine/impeller/Flutter-GPU.md),
which Flutter still marks as a preview. Where it does not run (Android 9 and
older, Android devices with a Vivante GPU, a browser without WebGL2,
`flutter test`) the [canvas renderer](#rendering-options) draws the map.
[doc/platform-support.md](doc/platform-support.md) has the details and their
sources.

## How it is tested

- **MapLibre's own render tests.** CI draws them on the GPU on Linux and
  macOS against a pinned MapLibre GL JS release, and fails when fewer pass
  than the floor in `tool/render_suite_floor.txt`. The [roadmap](ROADMAP.md)
  lists the kinds that still fail.
- **Real styles over real places.** OpenFreeMap's Liberty, Bright and
  Positron are drawn next to MapLibre GL JS and compared pixel by pixel.
- **Text.** The shaper and the bidirectional algorithm are held to HarfBuzz
  and to Unicode's conformance tests.
- **Speed.** Frame times are measured next to MapLibre GL JS on the same
  camera path. On a Mac an app that moves the map takes 332 to 406 ms of
  processor time a second and about 456 MB, and one with the package
  `maplibre` 0.5.0 takes 389 to 449 ms and about 542 MB. vmap does more of its
  work on the UI thread: its slowest frames build in 2.5 to 2.9 ms, against
  0.5. Every number, those where vmap loses too, is in
  [doc/versus-maplibre.md](doc/versus-maplibre.md), and what is still slow in
  [doc/performance-plan.md](doc/performance-plan.md).

## Status and roadmap

vmap is in its 0.x versions, so the API can still change between minor
versions. The [changelog](CHANGELOG.md) says what changed in each.

Next, in order: every platform run on real devices, and the MapLibre render
tests that still fail.
The [roadmap](ROADMAP.md) has each step and the decisions behind them.

## Working on vmap

[CONTRIBUTING.md](CONTRIBUTING.md) says how to build vmap, run its tests and
send a change. Bugs and questions go to the
[issue tracker](https://github.com/ArinFaraj/vmap/issues), and security
issues to the private report [SECURITY.md](SECURITY.md) describes.

## License

[MIT](LICENSE). vmap bundles Vazirmatn and Noto Sans Syriac Eastern under
the SIL Open Font License, its Unicode tables come from the Unicode
Character Database (Unicode License V3), and its WebGL2 backend comes from
[flutter_scene](https://pub.dev/packages/flutter_scene) (MIT). Text shaping,
the globe and some shaders follow MapLibre GL JS (BSD-3-Clause). Their
notices are in [NOTICES](NOTICES), which Flutter adds to the license page
of every app that uses vmap. Map data in the pictures is from
OpenStreetMap, through OpenFreeMap's tiles.
