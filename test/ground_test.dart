import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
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
}
