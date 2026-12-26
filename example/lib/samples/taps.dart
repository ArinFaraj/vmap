import 'package:material_ui/material_ui.dart';
import 'package:vmap/vmap.dart';

/// Names what is tapped on the base map, and paints a building red.
class TapsSample extends StatefulWidget {
  const TapsSample({super.key});

  @override
  State<TapsSample> createState() => _TapsSampleState();
}

class _TapsSampleState extends State<TapsSample> {
  VmapFeature? _picked;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Padding(
        padding: const EdgeInsets.all(8),
        child: Text(switch (_picked) {
          null => 'Tap the map',
          final f => '${f.properties['name'] ?? f.sourceLayer}',
        }),
      ),
      Expanded(
        child: Vmap(
          initialCamera: const VmapCamera(
            center: LatLng(36.19, 44.01),
            zoom: 16,
          ),
          data: const [
            VmapData.json(
              layers: [
                {
                  'id': 'picked-building',
                  'type': 'fill',
                  'source': 'openmaptiles',
                  'source-layer': 'building',
                  'before': 'building-3d',
                  'paint': {
                    'fill-color': '#E5484D',
                    'fill-opacity': [
                      'case',
                      [
                        '==',
                        ['feature-state', 'picked'],
                        true,
                      ],
                      0.6,
                      0,
                    ],
                  },
                },
              ],
            ),
          ],
          featureStates: [
            if (_picked case final feature?)
              VmapFeatureState.of(feature, const {'picked': true}),
          ],
          onTap: (_) => setState(() => _picked = null),
          onFeatureTap: (feature, _) => setState(() => _picked = feature),
        ),
      ),
    ],
  );
}
