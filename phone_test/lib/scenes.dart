import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:vmap/custom_layer.dart' show VmapCustomLayer;
import 'package:vmap/moving.dart';
import 'package:vmap/vmap.dart';
import 'package:vmap_scene/vmap_scene.dart';

/// Things that move on the map during a step.
abstract class Scene {
  List<VmapCustomLayer> get layers;

  /// The place the camera stays on, if any.
  ValueListenable<LatLng>? get followed => null;

  void tick(double seconds);
}

const _citadel = [
  LatLng(36.19326, 44.0092),
  LatLng(36.19278, 44.00807),
  LatLng(36.19188, 44.00688),
  LatLng(36.1912, 44.00641),
  LatLng(36.19049, 44.00678),
  LatLng(36.18949, 44.00798),
  LatLng(36.18933, 44.00961),
  LatLng(36.18957, 44.01036),
  LatLng(36.19048, 44.01166),
  LatLng(36.1912, 44.01201),
  LatLng(36.19201, 44.01196),
  LatLng(36.19319, 44.01062),
  LatLng(36.19333, 44.00967),
  LatLng(36.19326, 44.0092),
];

/// A car on a route round the citadel of Erbil, the camera on it.
class Drive extends Scene {
  final _route = VmapRoute(
    path: _citadel,
    parts: const [VmapRoutePart(300, 500, Color(0xFFE2543B))],
  );
  final _car = VmapFleet<int>(behindBuildings: 0.5);
  @override
  final ValueNotifier<LatLng> followed = ValueNotifier(_citadel.first);

  @override
  late final layers = [_route, _car];

  @override
  void tick(double seconds) {
    final metres = seconds * 14 % _route.length;
    _route.progress = metres;
    followed.value = _route.placeAt(metres);
    _car.move(
      0,
      followed.value,
      heading: _route.headingAt(metres),
      color: const Color(0xFF3D4FC0),
      scale: 1.5,
    );
  }
}

/// A thousand things around [middle], each told of its next place once a
/// second and gliding there.
class Crowd extends Scene {
  Crowd(this.middle) {
    for (var i = 0; i < count; i++) {
      _east.add((_random.nextDouble() - 0.5) * 2 * _reach);
      _north.add((_random.nextDouble() - 0.5) * 2 * _reach);
      _heading.add(_random.nextDouble() * 360);
      _tell(i, Duration.zero);
    }
  }

  static const count = 1000;
  static const _reach = 1500.0, _speed = 14.0;
  static const _colors = [
    Color(0xFFF2B705),
    Color(0xFF1FA36B),
    Color(0xFFE2543B),
    Color(0xFF3D6FE0),
  ];

  final LatLng middle;
  final _random = math.Random(7);
  final _fleet = VmapFleet<int>(behindBuildings: 0.4);
  final List<double> _east = [], _north = [], _heading = [];
  double _told = 0;

  @override
  late final layers = [_fleet];

  void _tell(int i, Duration over) {
    final a = _heading[i] * math.pi / 180;
    var east = _east[i], north = _north[i];
    if (over > Duration.zero) {
      east += math.sin(a) * _speed;
      north += math.cos(a) * _speed;
      if (math.max(east.abs(), north.abs()) > _reach) {
        _heading[i] = (_heading[i] + 180) % 360;
      }
    }
    _east[i] = east;
    _north[i] = north;
    _fleet.move(
      i,
      _offset(middle, east, north),
      heading: _heading[i],
      over: over,
      color: _colors[i % 4],
    );
  }

  @override
  void tick(double seconds) {
    if (seconds < _told) _told = seconds;
    final from = (_told * count).floor(), to = (seconds * count).floor();
    for (var n = math.max(from, to - count); n < to; n++) {
      _tell(n % count, const Duration(seconds: 1));
    }
    _told = seconds;
  }
}

/// Cars from a glTF model that drive down a street in Paris.
class Models extends Scene {
  static const _from = LatLng(48.863215, 2.333749);
  static const _to = LatLng(48.861985, 2.337851);

  static const _wheel = 2 * math.pi * 0.33;

  final _cars = VmapModelLayer(VmapModel.asset('assets/car.glb'));

  @override
  late final layers = [_cars];

  @override
  void tick(double seconds) {
    final north = _to.latitude - _from.latitude;
    final east = _to.longitude - _from.longitude;
    final narrow = east * math.cos(48.86 * math.pi / 180);
    final heading = math.atan2(narrow, north) * 180 / math.pi;
    final metres = math.sqrt(north * north + narrow * narrow) * 111320;
    _cars.places = [
      for (var i = 0; i < 12; i++)
        if ((seconds / 40 + i / 12) % 1 case final t)
          VmapModelPlace(
            LatLng(_from.latitude + north * t, _from.longitude + east * t),
            heading: heading,
            animation: VmapModelAnimation.at(t * metres / _wheel),
          ),
    ];
  }
}

/// People who walk across the square round [middle], each out of step.
class Walkers extends Scene {
  Walkers(this.middle) {
    for (var i = 0; i < count; i++) {
      _start.add((
        (_random.nextDouble() - 0.5) * _across,
        (_random.nextDouble() - 0.5) * _across,
        _random.nextDouble() * 360,
        _random.nextDouble(),
      ));
    }
  }

  static const count = 300;
  static const _across = 90.0, _speed = 1.35;
  static const _tints = [
    Color(0xFFFFFFFF),
    Color(0xFFE8B08A),
    Color(0xFFA8C4E8),
    Color(0xFFB7D8A8),
    Color(0xFFE8D48A),
  ];

  final LatLng middle;
  final _random = math.Random(11);
  final List<(double, double, double, double)> _start = [];
  final _people = VmapModelLayer(VmapModel.asset('assets/walker.glb'));

  @override
  late final layers = [_people];

  @override
  void tick(double seconds) => _people.places = [
    for (final (i, (east, north, heading, phase)) in _start.indexed)
      if (heading * math.pi / 180 case final a)
        VmapModelPlace(
          _offset(
            middle,
            _inside(east + math.sin(a) * _speed * seconds),
            _inside(north + math.cos(a) * _speed * seconds),
          ),
          heading: heading,
          tint: _tints[i % _tints.length],
          animation: VmapModelAnimation(name: 'Walk', phase: phase),
        ),
  ];

  static double _inside(double at) =>
      (at + _across / 2) % _across - _across / 2;
}

LatLng _offset(LatLng from, double east, double north) => LatLng(
  from.latitude + north / 111320,
  from.longitude + east / (111320 * math.cos(from.latitude * math.pi / 180)),
);
