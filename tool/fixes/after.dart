import 'package:flutter/widgets.dart';
import 'package:vmap/vmap.dart';

const plain = VmapData.json(sources: {}, layers: []);
final VmapData named = VmapData.json(sources: const {});
VmapData? maybe;
final overlays = <String, VmapData>{'none': const VmapData.json()};

VmapData pick(List<VmapData> from) => from.first;

class Page extends StatelessWidget {
  const Page({super.key, required this.overlay});

  final VmapData overlay;

  @override
  Widget build(BuildContext context) => Vmap(
    limits: VmapLimits(minZoom: 3, maxZoom: 17, maxPitch: 85),
    data: [overlay],
  );
}

final written = Vmap(
  data: [
    VmapData.json(
      sources: const {
        'a': {'type': 'geojson', 'data': 'https://example.com/a.json'},
      },
      layers: const [
        {'id': 'a', 'type': 'line', 'source': 'a'},
      ],
    ),
  ],
  initialCamera: const VmapCamera(center: LatLng(36.19, 44.01), zoom: 14),
);

final least = Vmap(limits: VmapLimits(minZoom: 3));
final most = Vmap(limits: VmapLimits(maxZoom: 17));
const tilt = Vmap(limits: VmapLimits(maxPitch: 85));
final leastAndMost = Vmap(limits: VmapLimits(minZoom: 3, maxZoom: 17));
final leastAndTilt = Vmap(limits: VmapLimits(minZoom: 3, maxPitch: 85));
final mostAndTilt = Vmap(limits: VmapLimits(maxZoom: 17, maxPitch: 85));
final untouched = Vmap(textStyle: const VmapTextStyle(fontFamily: 'Inter'));

final engine = VmapEngine(
  data: [plain],
  textStyle: const VmapTextStyle(fontFamily: 'Inter'),
);
final options = VmapEngineOptions(data: [plain]);
