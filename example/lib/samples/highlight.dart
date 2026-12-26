import 'package:material_ui/material_ui.dart';
import 'package:vmap/vmap.dart';

/// Three areas of the app's own; the one tapped last is red.
class HighlightSample extends StatefulWidget {
  const HighlightSample({super.key});

  @override
  State<HighlightSample> createState() => _HighlightSampleState();
}

class _HighlightSampleState extends State<HighlightSample> {
  VmapFeature? _picked;

  @override
  Widget build(BuildContext context) => Vmap(
    initialCamera: const VmapCamera(center: LatLng(36.19, 44.01), zoom: 13),
    data: [
      VmapData.json(
        sources: {
          'areas': {
            'type': 'geojson',
            'data': {
              'type': 'FeatureCollection',
              'features': [for (var i = 0; i < 3; i++) _area(i)],
            },
          },
        },
        layers: const [
          {
            'id': 'areas',
            'type': 'fill',
            'source': 'areas',
            'paint': {
              'fill-opacity': 0.5,
              'fill-color': [
                'case',
                [
                  '==',
                  ['feature-state', 'picked'],
                  true,
                ],
                '#E5484D',
                '#1A73E8',
              ],
            },
          },
        ],
        onTap: (feature, _) => setState(() => _picked = feature),
      ),
    ],
    featureStates: [
      if (_picked case final picked?)
        VmapFeatureState.of(picked, const {'picked': true}),
    ],
    onTap: (_) => setState(() => _picked = null),
  );
}

Map<String, Object?> _area(int i) {
  final west = 43.98 + i * 0.022;
  return {
    'type': 'Feature',
    'id': i + 1,
    'properties': <String, Object?>{},
    'geometry': {
      'type': 'Polygon',
      'coordinates': [
        [
          for (final (x, y) in [(0, 0), (1, 0), (1, 1), (0, 1), (0, 0)])
            [west + x * 0.018, 36.183 + y * 0.014],
        ],
      ],
    },
  };
}
