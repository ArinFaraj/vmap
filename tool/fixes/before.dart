import 'package:flutter/widgets.dart';
import 'package:vmap/vmap.dart';

const plain = VmapOverlay(sources: {}, layers: []);
final VmapOverlay named = VmapOverlay(sources: const {});
VmapOverlay? maybe;
final overlays = <String, VmapOverlay>{'none': const VmapOverlay()};

VmapOverlay pick(List<VmapOverlay> from) => from.first;

class Page extends StatelessWidget {
  const Page({super.key, required this.overlay});

  final VmapOverlay overlay;

  @override
  Widget build(BuildContext context) =>
      Vmap(overlay: overlay, minZoom: 3, maxZoom: 17, maxPitch: 85);
}

final written = Vmap(
  initialCamera: const VmapCamera(center: LatLng(36.19, 44.01), zoom: 14),
  overlay: VmapOverlay(
    sources: const {
      'a': {'type': 'geojson', 'data': 'https://example.com/a.json'},
    },
    layers: const [
      {'id': 'a', 'type': 'line', 'source': 'a'},
    ],
  ),
);

final least = Vmap(minZoom: 3);
final most = Vmap(maxZoom: 17);
const tilt = Vmap(maxPitch: 85);
final leastAndMost = Vmap(minZoom: 3, maxZoom: 17);
final leastAndTilt = Vmap(minZoom: 3, maxPitch: 85);
final mostAndTilt = Vmap(maxZoom: 17, maxPitch: 85);
final untouched = Vmap(textStyle: const VmapTextStyle(fontFamily: 'Inter'));

final engine = VmapEngine(
  overlay: plain,
  text: const VmapTextStyle(fontFamily: 'Inter'),
);
final options = VmapEngineOptions(overlay: plain);
