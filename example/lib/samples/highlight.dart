import 'package:material_ui/material_ui.dart';
import 'package:vmap/vmap.dart';

/// Three areas of the app's own; the one tapped last is red.
class HighlightSample extends StatefulWidget {
  const HighlightSample({super.key});

  @override
  State<HighlightSample> createState() => _HighlightSampleState();
}

class _HighlightSampleState extends State<HighlightSample> {
  static const _areas = [0, 1, 2];

  int? _picked;

  @override
  Widget build(BuildContext context) => Vmap(
    initialCamera: const VmapCamera(center: LatLng(36.19, 44.01), zoom: 13),
    data: [
      VmapData.areas(
        'areas',
        _areas,
        outline: _outline,
        idOf: (area) => area,
        layers: const [
          VmapFillLayer(
            opacity: VmapValue(0.5),
            color: VmapValue.when(
              'picked',
              yes: Color(0xFFE5484D),
              no: Color(0xFF1A73E8),
            ),
          ),
        ],
        states: {
          ?_picked: const {'picked'},
        },
        onTap: (area, _) => setState(() => _picked = area),
      ),
    ],
    onTap: (_) => setState(() => _picked = null),
  );
}

List<LatLng> _outline(int area) {
  final west = 43.98 + area * 0.022;
  return [
    for (final (x, y) in const [(0, 0), (1, 0), (1, 1), (0, 1)])
      LatLng(36.183 + y * 0.014, west + x * 0.018),
  ];
}
