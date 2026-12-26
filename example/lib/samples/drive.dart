import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:vmap/moving.dart';
import 'package:vmap/vmap.dart';

const _path = [
  LatLng(36.19326, 44.0092),
  LatLng(36.19313, 44.00878),
  LatLng(36.19278, 44.00807),
  LatLng(36.19239, 44.00745),
  LatLng(36.19188, 44.00688),
  LatLng(36.1912, 44.00641),
  LatLng(36.19049, 44.00678),
  LatLng(36.18997, 44.00738),
  LatLng(36.18949, 44.00798),
  LatLng(36.1894, 44.00881),
  LatLng(36.18933, 44.00961),
  LatLng(36.18957, 44.01036),
  LatLng(36.18992, 44.0111),
  LatLng(36.19048, 44.01166),
  LatLng(36.1912, 44.01201),
  LatLng(36.19201, 44.01196),
  LatLng(36.19267, 44.01137),
  LatLng(36.19319, 44.01062),
  LatLng(36.19333, 44.00967),
  LatLng(36.19326, 44.0092),
];

/// A car that drives round the citadel of Erbil, with the camera on it. What it has passed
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
    parts: const [VmapRoutePart(300, 500, Color(0xFFE2543B))],
  );
  final _cars = VmapFleet<String>(behindBuildings: 0.5);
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
    _cars.move(
      'mine',
      _place.value,
      heading: _route.headingAt(metres),
      color: Colors.indigo,
      scale: 1.5,
    );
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
