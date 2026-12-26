import 'package:material_ui/material_ui.dart';
import 'package:vmap/vmap.dart';

const _path = [
  LatLng(36.1930, 44.0053),
  LatLng(36.1921, 44.0061),
  LatLng(36.1908, 44.0064),
  LatLng(36.1890, 44.0087),
  LatLng(36.1872, 44.0101),
];

/// A line through places of the app's own, with the map opening on it.
class RouteSample extends StatefulWidget {
  const RouteSample({super.key});

  @override
  State<RouteSample> createState() => _RouteSampleState();
}

class _RouteSampleState extends State<RouteSample> {
  final _controller = VmapController()
    ..fitBounds(VmapBounds.around(_path), padding: const EdgeInsets.all(48));

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Vmap(
    controller: _controller,
    data: [
      VmapData.json(
        sources: {
          'route': {
            'type': 'geojson',
            'data': {
              'type': 'LineString',
              'coordinates': [
                for (final p in _path) [p.longitude, p.latitude],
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
    ],
  );
}
