import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:vmap/vmap.dart';

/// Someone walking round the citadel of Erbil. An app maps the positions of
/// its location plugin in this place.
Stream<VmapPosition> _walk() =>
    Stream.periodic(const Duration(seconds: 1), (i) {
      final a = i * 0.04;
      return VmapPosition(
        LatLng(36.1912 + 0.002 * math.sin(a), 44.0092 + 0.0025 * math.cos(a)),
        accuracy: 12,
        heading: (-a * 180 / math.pi) % 360,
      );
    });

/// The controls over the map: a compass, a scale bar and the user's place,
/// which the map follows until it is moved away.
class ControlsSample extends StatefulWidget {
  const ControlsSample({super.key});

  @override
  State<ControlsSample> createState() => _ControlsSampleState();
}

class _ControlsSampleState extends State<ControlsSample> {
  final _controller = VmapController(
    const VmapCamera(
      center: LatLng(36.1912, 44.0092),
      zoom: 16,
      bearing: 30,
      pitch: 45,
    ),
  );
  final _positions = _walk();
  var _follow = VmapFollow.none;
  var _night = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _followNext() => setState(
    () => _follow =
        VmapFollow.values[(_follow.index + 1) % VmapFollow.values.length],
  );

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Vmap(
        controller: _controller,
        style: _night ? VmapStyle.dark : VmapStyle.light,
      ),
      VmapUserLocation(
        _controller,
        positions: _positions,
        follow: _follow,
        onFollowEnded: () => setState(() => _follow = VmapFollow.none),
      ),
      PositionedDirectional(
        top: 12,
        end: 12,
        child: Column(
          spacing: 12,
          children: [
            IconButton.filledTonal(
              tooltip: _night ? 'Day' : 'Night',
              onPressed: () => setState(() => _night = !_night),
              icon: Icon(_night ? Icons.light_mode : Icons.dark_mode),
            ),
            IconButton.filledTonal(
              tooltip: 'Follow',
              onPressed: _followNext,
              icon: Icon(switch (_follow) {
                VmapFollow.none => Icons.location_searching,
                VmapFollow.position => Icons.my_location,
                VmapFollow.heading => Icons.explore,
              }),
            ),
            VmapCompass(_controller),
            VmapZoomButtons(_controller),
          ],
        ),
      ),
      PositionedDirectional(
        bottom: 12,
        start: 12,
        child: VmapScaleBar(_controller),
      ),
    ],
  );
}
