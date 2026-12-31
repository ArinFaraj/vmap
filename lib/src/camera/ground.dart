import 'dart:math' as math;
import 'dart:ui' show Offset;

import '../terrain/terrain.dart' show perMetreAt;
import 'view.dart';

/// Whether the ground, [height] world pixels high at fractions of the world,
/// stands between the camera of [view] and the point [wx], [wy] at height
/// [at]: the line of sight is walked over the heights, as MapLibre reads its
/// terrain depth. Its last tenth is left out, or what stands on a slope would
/// hide behind that slope.
bool hiddenByGround(
  MapView view,
  double Function(double wx, double wy) height,
  double wx,
  double wy,
  double at,
) {
  if (view.globe != null) return _hiddenOnGlobe(view, height, wx, wy, at);
  final w = view.worldSize;
  final (x: ex, y: ey, height: eh) = view.eye;
  final dx = wx * w - ex, dy = wy * w - ey, dh = at - eh;
  final margin = 0.002 * math.sqrt(dx * dx + dy * dy + dh * dh);
  const steps = 32;
  for (var i = 2; i < steps - 2; i++) {
    final t = i / steps;
    final x = ex + dx * t, y = ey + dy * t;
    if (height(x / w, y / w) > eh + dh * t + margin) return true;
  }
  return false;
}

/// [hiddenByGround] on the globe, or on the way to it.
bool _hiddenOnGlobe(
  MapView view,
  double Function(double wx, double wy) height,
  double wx,
  double wy,
  double at,
) {
  final w = view.worldSize;
  view.projectAt(wx * w, wy * w, at);
  final sx = view.outX, sy = view.outY, far = view.outDepth;
  if (sx < -1e5 || !(far > 0) || !sx.isFinite || !sy.isFinite) return false;
  final margin = 0.002 * far * view.cameraToCenterDistance;
  // The line of sight is long only where it is far above every hill. Of what
  // is left of it, the ground's bend is a parabola.
  final top = math.max(view.groundHighest - view.groundElevation, 0);
  final ceiling = top * perMetreAt(view) + margin;
  final eye = view.alongSight(sx, sy, 0).height;
  var from = 1 / 16;
  if (top > 0 && eye > ceiling && ceiling > at) {
    from = math.max(from, (eye - ceiling) / (eye - at) * 0.9);
  }
  final a = view.alongSight(sx, sy, far * from);
  final b = view.alongSight(sx, sy, far * (from + 1) / 2);
  final c = view.alongSight(sx, sy, far);
  const steps = 32;
  final last = (29 / 32 - from) / (1 - from);
  if (last <= 0) return false;
  for (var i = 0; i <= steps; i++) {
    final t = last * i / steps, u = 2 * t - 1;
    final p = -u * (1 - u) / 2, q = 1 - u * u, r = u * (1 + u) / 2;
    if (height(
          (a.x * p + b.x * q + c.x * r) / w,
          (a.y * p + b.y * q + c.y * r) / w,
        ) >
        a.height * p + b.height * q + c.height * r + margin) {
      return true;
    }
  }
  return false;
}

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
  Offset? toScreen(double wx, double wy) =>
      sees(wx, wy) ? Offset(view.outX, view.outY) : null;

  /// Whether the camera sees the place at [wx], [wy]. Where it stands on the
  /// screen is then in [MapView.outX] and [MapView.outY] of [view].
  bool sees(double wx, double wy) {
    _project(wx, wy);
    return view.outDepth > 0 &&
        view.outX.isFinite &&
        view.outY.isFinite &&
        view.outX >= -1e5;
  }

  /// How much of what stands at [wx], [wy] shows: a hill in front leaves a
  /// trace of it, as MapLibre's markers.
  double showing(double wx, double wy) => switch (_height) {
    final height? when hiddenByGround(view, height, wx, wy, height(wx, wy)) =>
      0.2,
    _ => 1,
  };

  /// Whether hills raise the ground.
  bool get isRaised => _height != null;

  /// The height of the ground at [wx], [wy] above the ground at the centre,
  /// in world pixels.
  double heightAt(double wx, double wy) => _height?.call(wx, wy) ?? 0;

  void _project(double wx, double wy) => view.projectAt(
    wx * view.worldSize,
    wy * view.worldSize,
    heightAt(wx, wy),
  );

  /// The place under screen point [at], in fractions of the world, or null
  /// where the sky is.
  ({double x, double y})? toGround(Offset at) {
    if (_height != null) return _onHills(at);
    if (view.globe != null) return _onGlobe(at);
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
    final globe = view.globe!;
    final start =
        globe.unproject(at.dx, at.dy) ??
        (globe.hasOwnEdge ? globe.horizon.under(at.dx, at.dy) : null);
    if (start == null) return null;
    final aside = start.x - view.centerX;
    var x = view.centerX + aside - aside.roundToDouble(), y = start.y;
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
