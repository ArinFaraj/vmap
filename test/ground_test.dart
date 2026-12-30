import 'dart:math' as math;
import 'dart:ui' show Size;

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/camera/globe.dart';
import 'package:vmap/src/camera/ground.dart';
import 'package:vmap/src/camera/view.dart';

MapView _view({
  double zoom = 13,
  double pitch = 0,
  double bearing = 0,
  double roll = 0,
  double globeness = 0,
}) => MapView(
  centerX: 0.62,
  centerY: 0.39,
  zoom: zoom,
  width: 800,
  height: 600,
  pitch: pitch,
  bearing: bearing,
  roll: roll,
  globeness: globeness,
);

const _points = [
  Offset(400, 300),
  Offset(40, 560),
  Offset(760, 500),
  Offset(300, 260),
];

void _expectBack(GroundView ground, List<Offset> points) {
  for (final p in points) {
    final at = ground.toGround(p);
    expect(at, isNotNull, reason: '$p');
    final back = ground.toScreen(at!.x, at.y);
    expect(back, isNotNull, reason: '$p');
    expect((back! - p).distance, lessThan(0.1), reason: '$p came to $back');
  }
}

void main() {
  test('a point of the flat ground comes back to where it was read', () {
    _expectBack(GroundView(_view(pitch: 55, bearing: 30, roll: 12)), _points);
  });

  test(
    'a rolled globe is the unrolled one turned, and is read where drawn',
    () {
      for (final globeness in [0.4, 1.0]) {
        final upright = _view(pitch: 45, bearing: 30, globeness: globeness);
        final view = _view(
          pitch: 45,
          bearing: 30,
          roll: 25,
          globeness: globeness,
        );
        final ground = GroundView(view);
        _expectBack(ground, _points);
        for (final p in _points) {
          final at = ground.toGround(p)!;
          final before = GroundView(upright).toScreen(at.x, at.y)!;
          final turned = view.rolled(before.dx, before.dy);
          expect(turned.x, closeTo(p.dx, 0.1));
          expect(turned.y, closeTo(p.dy, 0.1));
        }
      }
    },
  );

  test('on hills it is the slope facing the camera that is read', () {
    double hills(double x, double y) =>
        60 * math.sin(x * 60000) + 40 * math.cos(y * 45000);
    for (final pitch in [0.0, 50.0, 75.0]) {
      _expectBack(
        GroundView(_view(pitch: pitch, bearing: 200, roll: 5), hills),
        _points,
      );
    }
  });

  test('a peak above the horizon is found, and the sky beside it is not', () {
    double peak(double x, double y) {
      final view = _view();
      final dx = (x - 0.62) * view.worldSize;
      final dy = (y - 0.39) * view.worldSize + 1500;
      return math.max(0, 1600 - math.sqrt(dx * dx + dy * dy) * 2);
    }

    final ground = GroundView(_view(pitch: 80), peak);
    final top = ground.toScreen(0.62, 0.39 - 1500 / _view().worldSize)!;
    expect(ground.view.unproject(top.dx, top.dy + 2), isNull);
    expect(ground.toGround(top + const Offset(0, 60)), isNotNull);
    expect(ground.toGround(top - const Offset(0, 40)), isNull);
  });

  test('on the globe, and on the way to it, places come back too', () {
    for (final globeness in [1.0, 0.5]) {
      _expectBack(
        GroundView(
          _view(zoom: 3, pitch: 20, bearing: 15, globeness: globeness),
        ),
        const [Offset(400, 300), Offset(300, 380), Offset(480, 250)],
      );
    }
    expect(
      GroundView(_view(zoom: 0, globeness: 1)).toGround(const Offset(5, 5)),
      isNull,
    );
  });

  test('hills on the globe, and on the way to it, are read as drawn', () {
    for (final globeness in [1.0, 0.7, 0.2]) {
      for (final (zoom, high) in [(11.0, 1.0), (6.0, 0.1)]) {
        final view = _view(
          zoom: zoom,
          pitch: 55,
          bearing: 200,
          roll: 5,
          globeness: globeness,
        ).withGround(0, 0, 0);
        final world = view.worldSize;
        double hills(double x, double y) =>
            high *
            (60 * math.sin(x * world / 140) + 40 * math.cos(y * world / 185));
        final ground = GroundView(view, hills);
        expect(ground.isRaised, isTrue);
        _expectBack(ground, _points);
      }
    }
  });

  test('a ridge on the globe hides what is behind it', () {
    for (final globeness in [1.0, 0.5]) {
      final view = _view(
        zoom: 9,
        pitch: 60,
        globeness: globeness,
      ).withGround(0, 0, 0);
      final pixel = 1 / view.worldSize;
      final y = 0.39 - 600 * pixel;
      double ridge(double _, double wy) =>
          (wy - (0.39 - 300 * pixel)).abs() < 60 * pixel ? 400 : 0;
      expect(GroundView(view, ridge).showing(0.62, y), 0.2);
      expect(GroundView(view, ridge).showing(0.62, 0.39), 1);
      expect(GroundView(view, (_, _) => 0).showing(0.62, y), 1);
    }
  });

  test('a summit past the edge of the globe still faces the camera', () {
    MapView view(double highest) =>
        _view(zoom: 4, pitch: 60, globeness: 1).withGround(0, 0, highest);
    final globe = view(8000).globe!;
    var y = 0.39;
    while (true) {
      final (sx, sy, sz) = Globe.surface(0.62, y);
      if (!globe.faces(sx, sy, sz)) break;
      y -= 1e-4;
    }
    final (sx, sy, sz) = Globe.surface(0.62, y - 1e-4);
    const lift = 1 + 8000 / Globe.earthRadius;
    expect(globe.faces(sx, sy, sz), isFalse);
    expect(globe.faces(sx * lift, sy * lift, sz * lift), isTrue);
  });

  test('what stands behind a ridge shows as a trace', () {
    final view = _view(pitch: 60);
    final pixel = 1 / view.worldSize;
    final y = 0.39 - 600 * pixel;
    double ridge(double _, double wy) =>
        (wy - (0.39 - 300 * pixel)).abs() < 60 * pixel ? 400 : 0;
    expect(GroundView(view, ridge).showing(0.62, y), 0.2);
    expect(GroundView(view, ridge).showing(0.62, 0.39), 1);
    expect(GroundView(view, (_, _) => 0).showing(0.62, y), 1);
    expect(GroundView(view).showing(0.62, y), 1);
  });

  test('a rolled map of any shape finds its ground', () {
    for (final (width, height) in [
      (1200.0, 30.0),
      (900.0, 1.5),
      (0.5, 700.0),
      (0.3, 0.3),
      (800.0, 600.0),
    ]) {
      for (var pitch = 5.0; pitch <= 85; pitch += 5) {
        for (var roll = -180.0; roll <= 180; roll += 7.5) {
          for (final beyond in [0.0, 200.0]) {
            final corners = MapView(
              centerX: 0.62,
              centerY: 0.39,
              zoom: 13,
              width: width,
              height: height,
              pitch: pitch,
              roll: roll,
            ).ground(beyond: beyond);
            expect(
              corners.every((c) => c.x.isFinite && c.y.isFinite),
              isTrue,
              reason: '$width by $height, pitch $pitch, roll $roll',
            );
          }
        }
      }
    }
  });

  test('a globe turning flat puts places where the shaders draw them', () {
    MapView view(double globeness, double roll) => MapView(
      centerX: 0.55,
      centerY: 0.4,
      zoom: 5.5,
      width: 1000,
      height: 640,
      pitch: 30,
      roll: roll,
      globeness: globeness,
    );
    for (final roll in [0.0, 15.0]) {
      final flat = view(0, roll), round = view(1, roll);
      final turning = view(0.7, roll), ground = GroundView(turning);
      final world = flat.worldSize;
      var seen = 0;
      for (var x = 0.4; x < 0.7; x += 0.002) {
        for (var y = 0.25; y < 0.65; y += 0.002) {
          round.projectAt(x * world, y * world, 0);
          if (round.outX < -1e5) continue;
          flat.projectAt(x * world, y * world, 0);
          final a = flat.outDepth * 0.3, b = round.outDepth * 0.7;
          final at = Offset(
            (flat.outX * a + round.outX * b) / (a + b),
            (flat.outY * a + round.outY * b) / (a + b),
          );
          final drawn =
              a + b > 0 && (Offset.zero & const Size(1000, 640)).contains(at);
          final put = ground.toScreen(x, y);
          if (drawn) {
            seen++;
            expect((put! - at).distance, lessThan(0.01));
          } else if (put != null) {
            expect(
              (Offset.zero & const Size(1000, 640)).contains(put),
              isFalse,
            );
          }
        }
      }
      expect(seen, greaterThan(100));
    }
  });
}
