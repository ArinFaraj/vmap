import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/camera/globe.dart';
import 'package:vmap/src/camera/ground.dart';
import 'package:vmap/src/camera/mercator.dart' as mercator;
import 'package:vmap/src/camera/view.dart';

import 'support/globe_edge.dart';

MapView _view(
  double zoom,
  double pitch, {
  double lat = 35,
  double bearing = 0,
  double width = 1550,
  double height = 1074,
}) => MapView(
  centerX: mercator.worldX(45),
  centerY: mercator.worldY(lat),
  zoom: zoom,
  width: width,
  height: height,
  bearing: bearing,
  pitch: pitch,
).withGlobe(((6.5 - zoom) / 1.5).clamp(0, 1), ownEdge: true);

/// For columns of the screen, the highest ground that is drawn, and how far
/// under nearer ground any is drawn that this should hide.
List<({double x, double top, double under})> _columns(MapView view) {
  const columns = 24, across = 480, down = 480;
  final globe = view.globe!, m = globe.matrix, plane = globe.plane;
  final drawn = List.generate(columns, (_) => <(double, double)>[]);
  for (var i = 0; i < across; i++) {
    for (var j = 1; j < down; j++) {
      final mx = view.centerX + i / across - 0.5, my = j / down;
      final (sx, sy, sz) = Globe.surface(mx, my);
      if (plane[0] * sx + plane[1] * sy + plane[2] * sz + plane[3] < 0) {
        continue;
      }
      final (px, py, pz) = globe.ground(mx, my);
      final w = m[3] * px + m[7] * py + m[11] * pz + m[15];
      if (w < view.cameraToCenterDistance * 0.2) continue;
      final x = ((m[0] * px + m[4] * py + m[8] * pz + m[12]) / w + 1) / 2;
      final y = (1 - (m[1] * px + m[5] * py + m[9] * pz + m[13]) / w) / 2;
      if (x < 0 || x >= 1) continue;
      drawn[(x * columns).floor()].add((w, y * view.height));
    }
  }
  return [
    for (final (i, points) in drawn.indexed)
      () {
        points.sort((a, b) => a.$1.compareTo(b.$1));
        var top = double.infinity, under = 0.0;
        for (final (_, y) in points) {
          if (y < top) {
            top = y;
          } else if (top < view.height) {
            under = math.max(under, y - top);
          }
        }
        return (x: (i + 0.5) / columns * view.width, top: top, under: under);
      }(),
  ];
}

void main() {
  test('between globe and flat map the ground ends at the edge of its air', () {
    for (final lat in [0.0, 35.0, 60.0]) {
      for (final bearing in [0.0, 60.0, 180.0]) {
        for (final zoom in [4.9, 5.1, 5.4, 5.7, 6.0, 6.3, 6.45]) {
          for (final pitch in [60.0, 75.0]) {
            final view = _view(zoom, pitch, lat: lat, bearing: bearing);
            for (final (:x, :top, :under) in _columns(view)) {
              final edge = edgeRow(view, x);
              if (edge < 0) continue;
              final at = 'zoom $zoom, pitch $pitch, $lat north, to $bearing';
              expect(top, lessThan(edge + 4), reason: 'a gap at $at, $x');
              expect(top, greaterThan(edge - 40), reason: 'past it at $at, $x');
              expect(under, lessThan(30), reason: 'seen through at $at, $x');
            }
          }
        }
      }
    }
  });

  test('the edge goes from the globe to the flat map without a jump', () {
    for (final pitch in [66.0, 75.0]) {
      for (final bearing in [0.0, 60.0, 180.0]) {
        double? before;
        for (var zoom = 4.95; zoom < 6.5; zoom += 0.01) {
          final edge = edgeRow(_view(zoom, pitch, bearing: bearing), 700);
          if (before != null) {
            expect((edge - before).abs(), lessThan(14), reason: '$zoom $pitch');
          }
          before = edge;
        }
        final flat = _view(6.4999, pitch, bearing: bearing);
        expect(edgeRow(flat, 700), closeTo(flat.horizonY, 2));
      }
    }
  });

  test('the ground is known to fill the screen only where it does', () {
    var full = 0, open = 0;
    for (final pitch in [20.0, 45.0, 60.0, 75.0]) {
      for (var zoom = 5.05; zoom < 6.5; zoom += 0.1) {
        final view = _view(zoom, pitch, bearing: 40);
        final top = math.max(edgeRow(view, 0), edgeRow(view, view.width));
        if (top.abs() < 1) continue;
        expect(view.globe!.fillsView, top < 0, reason: 'zoom $zoom, $pitch');
        top < 0 ? full++ : open++;
      }
    }
    expect(full, greaterThan(10));
    expect(open, greaterThan(10));
  });

  test('a finger finds each place in view, up to the edge', () {
    for (final zoom in [5.1, 5.4, 5.7, 6.0, 6.3]) {
      final view = _view(zoom, 70, bearing: 30);
      final ground = GroundView(view);
      var found = 0;
      for (var x = 25.0; x < view.width; x += 100) {
        for (var y = view.height - 5; y > edgeRow(view, x) + 6; y -= 40) {
          final place = ground.toGround(Offset(x, y));
          expect(place, isNotNull, reason: 'zoom $zoom at $x, $y');
          final back = ground.toScreen(place!.x, place.y)!;
          expect((back - Offset(x, y)).distance, lessThan(0.1));
          found++;
        }
        final y = edgeRow(view, x) - 6;
        if (y > 0) expect(ground.toGround(Offset(x, y)), isNull);
      }
      expect(found, greaterThan(100));
    }
  });
}
