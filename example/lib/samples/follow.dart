import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:vmap/vmap.dart';

/// A camera that stays on something that moves until a finger drags the map
/// away, and goes back to it at a tap on the button.
class FollowSample extends StatefulWidget {
  const FollowSample({super.key});

  @override
  State<FollowSample> createState() => _FollowSampleState();
}

class _FollowSampleState extends State<FollowSample>
    with SingleTickerProviderStateMixin {
  final _place = ValueNotifier(_at(0));
  late final _controller = VmapController(
    VmapCamera(center: _place.value, zoom: 15),
  );
  late final _clock = createTicker(
    (time) => _place.value = _at(time.inMicroseconds / 1e6),
  );

  @override
  void initState() {
    super.initState();
    unawaited(_clock.start());
    unawaited(_controller.follow(_place));
  }

  @override
  void dispose() {
    _clock.dispose();
    _controller.dispose();
    _place.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      ValueListenableBuilder(
        valueListenable: _place,
        builder: (context, place, child) => Vmap(
          controller: _controller,
          markers: [VmapMarker(point: place, name: 'Bus', child: child!)],
        ),
        child: const Icon(Icons.directions_bus, color: Colors.red),
      ),
      PositionedDirectional(
        end: 16,
        bottom: 48,
        child: FloatingActionButton(
          tooltip: 'Follow the bus',
          onPressed: () => unawaited(_controller.follow(_place)),
          child: const Icon(Icons.my_location),
        ),
      ),
    ],
  );
}

/// Round the citadel, once in two minutes.
LatLng _at(double seconds) {
  final angle = seconds * 2 * pi / 120;
  return LatLng(36.1912 + 0.0045 * sin(angle), 44.0092 + 0.0055 * cos(angle));
}
