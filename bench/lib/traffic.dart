import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart' show Alignment;
import 'package:vmap/custom_layer.dart' show VmapCustomLayer;
import 'package:vmap/moving.dart';
import 'package:vmap/vmap.dart';

/// A route across what [from] shows, and [count] moving things around it.
class Traffic {
  Traffic(this.from, this.count) : _random = math.Random(7) {
    final path = [for (var i = 0; i <= 400; i++) _path(i / 400)];
    route.setPath(path);
    route.setPath(path, parts: [_slow(0.55, 0.62), _slow(0.68, 0.7)]);
    for (var i = 0; i < count; i++) {
      _next(i, Duration.zero);
      fleet.restyle(i, icon: i % 9 == 0 ? 1 : 0, color: _colors[i % 4]);
    }
  }

  final VmapCamera from;
  final math.Random _random;
  final int count;
  int _turn = 0;

  static const _colors = [
    ui.Color(0xFFF2B705),
    ui.Color(0xFF1FA36B),
    ui.Color(0xFFE2543B),
    ui.Color(0xFF3D6FE0),
  ];

  final VmapRoute route = VmapRoute();
  final VmapFleet<int> fleet = VmapFleet(icons: [VmapFleetIcon.arrow, _pin]);

  static final _pin = VmapFleetIcon.drawn(
    const ui.Size(22, 28),
    (canvas, size) => canvas
      ..drawPath(
        ui.Path()
          ..moveTo(11, 28)
          ..lineTo(6, 18)
          ..lineTo(16, 18)
          ..close(),
        ui.Paint(),
      )
      ..drawCircle(const ui.Offset(11, 11), 10, ui.Paint())
      ..drawCircle(
        const ui.Offset(11, 11),
        8,
        ui.Paint()..color = const ui.Color(0xFFFFFFFF),
      ),
    stands: true,
    anchor: Alignment.bottomCenter,
  );

  LatLng _off(double east, double north) {
    final scale = 360 / 512 / math.pow(2, from.zoom);
    return LatLng(
      from.center.latitude +
          north * scale * math.cos(from.center.latitude * math.pi / 180),
      from.center.longitude + east * scale,
    );
  }

  LatLng _path(double t) => _off(
    -700 + t * 1400 + math.sin(t * 9) * 60,
    -260 + t * 900 + math.sin(t * 14) * 90,
  );

  VmapRoutePart _slow(double from, double to) => VmapRoutePart(
    route.length * from,
    route.length * to,
    const ui.Color(0xFFE2543B),
  );

  void _next(int id, Duration over) => fleet.move(
    id,
    _off(
      (_random.nextDouble() - 0.5) * 1600,
      (_random.nextDouble() - 0.35) * 1300,
    ),
    heading: _random.nextDouble() * 360,
    over: over,
  );

  late final List<VmapCustomLayer> layers = [route, fleet];

  /// Moves along the route to [at] of a tenth of it.
  void drive(double at) => route.progress = route.length * (0.3 + at * 0.1);

  /// Tells the next [some] things where they will be in a second.
  void tell(int some) {
    for (var i = 0; i < some; i++) {
      _next((_turn += 61) % count, const Duration(seconds: 1));
    }
  }
}
