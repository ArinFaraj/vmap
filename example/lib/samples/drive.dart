import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:vmap/moving.dart';
import 'package:vmap/vmap.dart';

const _path = [
  LatLng(36.1930, 44.0053),
  LatLng(36.1921, 44.0061),
  LatLng(36.1908, 44.0064),
  LatLng(36.1890, 44.0087),
  LatLng(36.1872, 44.0101),
];

/// A car that drives along its route, with the camera on it. What it has passed
/// is grey, slow traffic red, and buildings before the route show it faintly.
class DriveSample extends StatefulWidget {
  const DriveSample({super.key});

  @override
  State<DriveSample> createState() => _DriveSampleState();
}

class _DriveSampleState extends State<DriveSample>
    with SingleTickerProviderStateMixin {
  final _route = VmapRoute(
    path: _path,
    parts: const [VmapRoutePart(500, 750, Color(0xFFE2543B))],
  );
  final _cars = VmapFleet<String>();
  final _place = ValueNotifier(_path.first);
  late final _controller = VmapController(
    VmapCamera(center: _place.value, zoom: 16.5, pitch: 50),
  );
  late final _clock = createTicker(_drive);

  @override
  void initState() {
    super.initState();
    unawaited(_clock.start());
    unawaited(_controller.follow(_place));
  }

  void _drive(Duration time) {
    final metres = time.inMicroseconds / 1e6 * 12 % _route.length;
    _route.progress = metres;
    _place.value = _route.placeAt(metres);
    _cars.move('mine', _place.value, heading: _route.headingAt(metres));
  }

  @override
  void dispose() {
    _clock.dispose();
    _controller.dispose();
    _place.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      Vmap(controller: _controller, customLayers: [_route, _cars]);
}
