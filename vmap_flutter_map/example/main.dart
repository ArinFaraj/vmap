import 'package:flutter/widgets.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:vmap/vmap.dart';
import 'package:vmap_flutter_map/vmap_flutter_map.dart';

void main() => runApp(const ExampleApp());

const _markers = [
  NamedMarker(
    name: 'Citadel',
    point: LatLng(36.19114, 44.00921),
    child: DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Color(0xFFE5484D),
      ),
    ),
  ),
];

/// A MapLibre style under flutter_map's own markers, moved by vmap's
/// gestures.
class ExampleApp extends StatefulWidget {
  const ExampleApp({super.key});

  @override
  State<ExampleApp> createState() => _ExampleAppState();
}

class _ExampleAppState extends State<ExampleApp> {
  final _controller = MapController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => WidgetsApp(
    color: const Color(0xFF1A73E8),
    builder: (context, _) => VmapGestures(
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
            markers: _markers,
          ),
          const MarkerLayer(markers: _markers),
          SimpleAttributionLayer.singleLink(
            text: 'OpenFreeMap © OpenMapTiles Data from OpenStreetMap',
          ),
        ],
      ),
    ),
  );
}
