# flutter_map

An app on [flutter_map](https://pub.dev/packages/flutter_map) can draw vmap's
maps in it with `vmap_flutter_map`. A new app is better off with `Vmap`, which
also tilts and has buildings, terrain and the globe.

The package is not on pub.dev yet. Until then take both from the repository:

```yaml
dependencies:
  flutter_map: ^8.4.0
  vmap_flutter_map:
    git:
      url: https://github.com/ArinFaraj/vmap.git
      path: vmap_flutter_map
```

[Flutter GPU](show-a-map.md#2-switch-flutter-gpu-on) has to be on here too.

```dart
import 'package:flutter_map/flutter_map.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vmap/vmap.dart';
import 'package:vmap_flutter_map/vmap_flutter_map.dart';

void main() => runApp(const MaterialApp(home: LayerPage()));

const markers = [
  NamedMarker(
    name: 'Citadel',
    point: LatLng(36.19114, 44.00921),
    alignment: Alignment.topCenter,
    child: Icon(Icons.location_on, color: Colors.red),
  ),
];

class LayerPage extends StatefulWidget {
  const LayerPage({super.key});

  @override
  State<LayerPage> createState() => _LayerPageState();
}

class _LayerPageState extends State<LayerPage> {
  final _controller = MapController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: VmapGestures(
      controller: _controller,
      child: FlutterMap(
        mapController: _controller,
        options: const MapOptions(
          initialCenter: LatLng(36.19, 44.01),
          initialZoom: 15,
          interactionOptions: InteractionOptions(flags: InteractiveFlag.none),
        ),
        children: [
          const VmapLayer(
            config: VmapConfig(userAgent: 'com.example.app'),
            markers: markers,
          ),
          const MarkerLayer(markers: markers),
          SimpleAttributionLayer.singleLink(
            text: 'OpenFreeMap © OpenMapTiles Data from OpenStreetMap',
          ),
        ],
      ),
    ),
  );
}
```

- `VmapLayer` goes where a `TileLayer` would. It takes the `style`, `data`,
  `labels` and `config` that `Vmap` takes.
- Show the credit yourself, as with a `TileLayer`: the layer draws none.
- Give the markers to both layers: names on the map keep clear of them, and
  the map writes the names of `NamedMarker`s.
- `VmapGestures` is optional. With it, switch flutter_map's own gestures off as
  above.
- flutter_map takes the taps, so `onTap` of a `VmapData` is not called.
- flutter_map's zooms are one higher than vmap's.
