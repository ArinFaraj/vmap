import 'dart:math' as math;
import 'dart:ui' show Offset;

import 'view.dart';

/// What a map's camera sees of the ground as it is drawn, raised by heights
/// or bent into the globe: where places stand on the screen, and which
/// place is under a point of it.
class GroundView {
  GroundView(this.view, [this._height]);

  /// The camera, on the globe where the map is.
  final MapView view;

  /// The height in world pixels of the ground at fractions of the world,
  /// above the ground at the centre. Null where it is flat.
  final double Function(double wx, double wy)? _height;

  /// Where the place at [wx], [wy], in fractions of the world, stands on
  /// the screen, or null when the camera does not see it.
  Offset? toScreen(double wx, double wy) {
    _project(wx, wy);
    if (!(view.outDepth > 0) ||
        !view.outX.isFinite ||
        !view.outY.isFinite ||
        view.outX < -1e5) {
      return null;
    }
    return Offset(view.outX, view.outY);
  }

  void _project(double wx, double wy) => view.projectAt(
    wx * view.worldSize,
    wy * view.worldSize,
    _height?.call(wx, wy) ?? 0,
  );

  /// The place under screen point [at], in fractions of the world, or null
  /// where the sky is.
  ({double x, double y})? toGround(Offset at) {
    if (view.globe != null) return _onGlobe(at);
    if (_height != null) return _onHills(at);
    final flat = view.unproject(at.dx, at.dy);
    if (flat == null) return null;
    return (x: flat.x / view.worldSize, y: flat.y / view.worldSize);
  }

  /// Walks along the line of sight until it goes into the ground, then
  /// halves the step it did so in.
  ({double x, double y})? _onHills(Offset at) {
    final world = view.worldSize;
    double above(double t) {
      final p = view.alongSight(at.dx, at.dy, t);
      return p.height - _height!(p.x / world, p.y / world);
    }

    const steps = 256, nearest = 0.02, farthest = 60.0;
    final further = math.pow(farthest / nearest, 1 / steps).toDouble();
    var before = nearest;
    for (var i = 0; i < steps; i++) {
      final t = before * further;
      if (above(t) > 0) {
        before = t;
        continue;
      }
      var over = before, under = t;
      for (var k = 0; k < 24; k++) {
        final middle = (over + under) / 2;
        if (above(middle) > 0) {
          over = middle;
        } else {
          under = middle;
        }
      }
      final p = view.alongSight(at.dx, at.dy, under);
      return (x: p.x / world, y: p.y / world);
    }
    return null;
  }

  /// Starts from the place on the whole globe and corrects it by where that
  /// is drawn, as the map may be part of the way from flat to round.
  ({double x, double y})? _onGlobe(Offset at) {
    final start = view.globe!.unproject(at.dx, at.dy);
    if (start == null) return null;
    var x = start.x, y = start.y;
    final step = 0.5 / view.worldSize;
    for (var i = 0; i < 12; i++) {
      final here = toScreen(x, y);
      if (here == null) return null;
      final off = at - here;
      if (off.distanceSquared < 1e-4) return (x: x, y: y);
      final east = toScreen(x + step, y), south = toScreen(x, y + step);
      if (east == null || south == null) return null;
      final a = (east.dx - here.dx) / step, c = (east.dy - here.dy) / step;
      final b = (south.dx - here.dx) / step, d = (south.dy - here.dy) / step;
      final area = a * d - b * c;
      if (area.abs() < 1e-9) return null;
      x += (off.dx * d - off.dy * b) / area;
      y += (off.dy * a - off.dx * c) / area;
    }
    return null;
  }
}
