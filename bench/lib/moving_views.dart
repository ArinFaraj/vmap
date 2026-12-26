import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart' show Alignment;
import 'package:vmap/moving.dart';
import 'package:vmap/vmap.dart';

import 'fixed_views.dart' as views;

/// The fixed views with a route and THINGS moving things over them, a sixtieth
/// of which hear of their next position in every frame, as if each did once a
/// second. Run by tool/fixed_views.sh --moving.
Future<void> main() {
  views.beforeFrame = (engine, from, at) {
    if (!identical(engine, _engine)) {
      _engine = engine;
      _traffic = _Traffic(from);
      engine.customLayers = [_traffic.route, _traffic.fleet];
    }
    _traffic.go(at);
  };
  return views.main();
}

VmapEngine? _engine;
late _Traffic _traffic;

class _Traffic {
  _Traffic(this.from) : _random = math.Random(7) {
    route.setPath([
      for (var i = 0; i <= 400; i++) _path(i / 400),
    ], parts: _parts(const []));
    route.setPath(route.path, parts: _parts([0.55, 0.62, 0.68, 0.7]));
    for (var i = 0; i < _count; i++) {
      _next(i, Duration.zero);
      fleet.restyle(i, icon: i % 9 == 0 ? 1 : 0, color: _colors[i % 4]);
    }
  }

  final VmapCamera from;
  final math.Random _random;
  final int _count = int.parse(Platform.environment['THINGS'] ?? '1000');
  int _turn = 0;
  double _at = 0;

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

  List<VmapRoutePart> _parts(List<double> at) => [
    for (var i = 0; i + 1 < at.length; i += 2)
      VmapRoutePart(
        route.length * at[i],
        route.length * at[i + 1],
        const ui.Color(0xFFE2543B),
      ),
  ];

  void _next(int id, Duration over) => fleet.move(
    id,
    _off(
      (_random.nextDouble() - 0.5) * 1600,
      (_random.nextDouble() - 0.35) * 1300,
    ),
    heading: _random.nextDouble() * 360,
    over: over,
  );

  void go(double at) {
    route.progress = route.length * (0.3 + at * 0.1);
    if (at == _at) return;
    _at = at;
    for (var i = 0; i * 60 < _count; i++) {
      _next((_turn += 61) % _count, const Duration(seconds: 1));
    }
  }
}
