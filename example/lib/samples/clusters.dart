import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:vmap/vmap.dart';

/// Points of the app's own, gathered into clusters. A tap on a cluster zooms
/// to where it comes apart.
class ClustersSample extends StatefulWidget {
  const ClustersSample({super.key});

  @override
  State<ClustersSample> createState() => _ClustersSampleState();
}

class _ClustersSampleState extends State<ClustersSample> {
  final _controller = VmapController(
    const VmapCamera(center: LatLng(36.19, 44.01), zoom: 11),
  );
  final _shops = _someShops();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _tapped(VmapFeature feature, LatLng point) async {
    final cluster = feature.properties['cluster_id'];
    if (cluster is! int) {
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(content: Text('${feature.properties['name']}')),
        );
      return;
    }
    final zoom = await _controller.clusterExpansionZoom('shops', cluster);
    await _controller.easeTo(
      _controller.camera.copyWith(center: point, zoom: zoom),
    );
  }

  @override
  Widget build(BuildContext context) => Vmap(
    controller: _controller,
    data: [
      VmapData.json(
        sources: {
          'shops': {'type': 'geojson', 'data': _shops, 'cluster': true},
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
            'id': 'counts',
            'type': 'symbol',
            'source': 'shops',
            'filter': ['has', 'point_count'],
            'layout': {
              'text-field': ['get', 'point_count_abbreviated'],
              'text-size': 13,
              'text-allow-overlap': true,
            },
            'paint': {'text-color': '#FFFFFF'},
          },
          {
            'id': 'shops',
            'type': 'circle',
            'source': 'shops',
            'filter': [
              '!',
              ['has', 'point_count'],
            ],
            'paint': {'circle-radius': 8, 'circle-color': '#1A73E8'},
          },
        ],
        onTap: _tapped,
      ),
    ],
  );
}

Map<String, Object?> _someShops() {
  final random = Random(7);
  return {
    'type': 'FeatureCollection',
    'features': [
      for (var i = 0; i < 300; i++)
        {
          'type': 'Feature',
          'id': i,
          'properties': {'name': 'Shop $i'},
          'geometry': {
            'type': 'Point',
            'coordinates': [
              43.95 + random.nextDouble() * 0.12,
              36.14 + random.nextDouble() * 0.1,
            ],
          },
        },
    ],
  };
}
