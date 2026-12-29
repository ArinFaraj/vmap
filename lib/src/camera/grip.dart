import 'dart:math' as math;
import 'dart:ui' show Offset;

import 'package:latlong2/latlong.dart' show LatLng;

import 'globe.dart';
import 'ground.dart';
import 'map_camera.dart';

/// Moves a camera as fingers on the map do: the place under a finger stays
/// under it, on the flat map, over hills and on the globe.
class CameraGrip {
  const CameraGrip(this._see);

  /// What a camera sees of the ground.
  final GroundView Function(VmapCamera camera) _see;

  /// A glide leaves with the ground under the finger, but no more than this
  /// many times as fast as the finger: far off on a tilted map the ground
  /// moves many times as fast, and near it would rush by.
  static const _fastest = 3.0;

  /// How squarely the camera must see a place on the globe to hold it.
  /// Nearer the edge a pixel is worth ever more degrees, and the hold eases
  /// into turning the globe by its middle.
  static const _square = 0.3;

  /// [camera] moved so the place under [from] comes to [to].
  VmapCamera drag(VmapCamera camera, Offset from, Offset to) {
    if (from == to) return camera;
    final ground = _see(camera), view = ground.view;
    if (view.globe != null) return _spin(camera, ground, from, to);
    final height = _heightUnder(ground, from);
    final a = view.grip(from.dx, from.dy, height);
    final b = view.grip(to.dx, to.dy, height);
    return cameraMovedTo(
      camera,
      camera.worldX + (a.x - b.x) / view.worldSize,
      camera.worldY + (a.y - b.y) / view.worldSize,
    );
  }

  /// [camera] zoomed to [zoom] and turned by [turn] degrees, the place under
  /// [about] staying where it is.
  VmapCamera zoomAbout(
    VmapCamera camera,
    Offset about, {
    required double zoom,
    double turn = 0,
  }) {
    final next = camera.copyWith(
      zoom: zoom,
      bearing: normalBearing(camera.bearing + turn),
    );
    final ground = _see(camera), view = ground.view;
    if (view.globe case final globe?) {
      final place = ground.toGround(about);
      if (place == null) return next;
      final hold = ((globe.facing(place.x, place.y) - 0.1) / (_square - 0.1))
          .clamp(0.0, 1.0);
      if (hold == 0) return next;
      final seen = _see(next), then = seen.view;
      if (then.globe == null) {
        final height = seen.heightAt(place.x, place.y);
        final b = then.grip(about.dx, about.dy, height);
        final x = place.x - b.x / then.worldSize;
        final y = place.y - b.y / then.worldSize;
        return cameraMovedTo(
          next,
          next.worldX + (x - x.roundToDouble()) * hold,
          next.worldY + y * hold,
        );
      }
      final to = _placing(next, place, about);
      if (to == null) return next;
      return _GlobeTurn.between(next, to).applied(next, _see(next), hold);
    }
    final height = _heightUnder(ground, about);
    final a = view.grip(about.dx, about.dy, height);
    final then = next.view(view.width, view.height);
    final b = then.grip(
      about.dx,
      about.dy,
      height * then.worldSize / view.worldSize,
    );
    return cameraMovedTo(
      next,
      camera.worldX + a.x / view.worldSize - b.x / then.worldSize,
      camera.worldY + a.y / view.worldSize - b.y / then.worldSize,
    );
  }

  /// Where a finger that let go at [from] while moving along [by] sends
  /// [camera], at each share of [by] gone. The ground keeps one direction and
  /// slows evenly, however the map is tilted.
  VmapCamera Function(double share) slide(
    VmapCamera camera,
    Offset from,
    Offset by,
  ) {
    final far = by.distance;
    if (far == 0) return (_) => camera;
    final ground = _see(camera), view = ground.view;
    if (view.globe != null) {
      const probe = 8.0;
      final turn = _GlobeTurn.between(
        camera,
        _spin(camera, ground, from, from + by * (probe / far)),
      );
      return (share) => turn.applied(camera, ground, share * far / probe);
    }
    final height = _heightUnder(ground, from);
    final to = from + by / far;
    final a = view.grip(from.dx, from.dy, height);
    final b = view.grip(to.dx, to.dy, height);
    var x = a.x - b.x, y = a.y - b.y;
    final times = math.sqrt(x * x + y * y);
    if (times > _fastest) {
      x *= _fastest / times;
      y *= _fastest / times;
    }
    return (share) => cameraMovedTo(
      camera,
      camera.worldX + x * far * share / view.worldSize,
      camera.worldY + y * far * share / view.worldSize,
    );
  }

  static double _heightUnder(GroundView ground, Offset at) {
    if (!ground.isRaised) return 0;
    final place = ground.toGround(at);
    return place == null ? 0 : ground.heightAt(place.x, place.y);
  }

  VmapCamera _spin(
    VmapCamera camera,
    GroundView ground,
    Offset from,
    Offset to,
  ) {
    final globe = ground.view.globe!;
    final plain = _GlobeTurn.byMiddle(camera, ground, to - from);
    final place = ground.toGround(from), there = ground.toGround(to);
    if (place == null || there == null) {
      return plain.applied(camera, ground, 1);
    }
    final facing = math.min(
      globe.facing(place.x, place.y),
      globe.facing(there.x, there.y),
    );
    final held = _placing(camera, place, to);
    if (held == null || facing <= 0) return plain.applied(camera, ground, 1);
    final exact = _GlobeTurn.between(camera, held);
    final most =
        plain.arc *
        (facing >= _square
            ? 2 / _square
            : 1 + (1 / _square - 1) * facing / _square);
    final share = exact.arc > most ? most / exact.arc : 1.0;
    return share == 1 ? held : exact.applied(camera, ground, share);
  }

  /// The camera of [camera]'s bearing, tilt and size of globe that shows
  /// [place] at [to], or null where none does.
  VmapCamera? _placing(
    VmapCamera camera,
    ({double x, double y}) place,
    Offset to,
  ) {
    final start = _see(camera);
    final step = 0.25 * _GlobeTurn.degreesPerPixel(start);
    var turn = const _GlobeTurn(0, 0);
    Offset? missed(_GlobeTurn turn) {
      final at = _see(turn.applied(camera, start, 1))
          .toScreen(place.x, place.y);
      return at == null ? null : at - to;
    }

    for (var i = 0; i < 12; i++) {
      final off = missed(turn);
      if (off == null) return null;
      if (off.distanceSquared < 1e-6) return turn.applied(camera, start, 1);
      final east = missed(_GlobeTurn(turn.east + step, turn.north));
      final north = missed(_GlobeTurn(turn.east, turn.north + step));
      if (east == null || north == null) return null;
      final a = (east.dx - off.dx) / step, c = (east.dy - off.dy) / step;
      final b = (north.dx - off.dx) / step, d = (north.dy - off.dy) / step;
      final area = a * d - b * c;
      if (area.abs() < 1e-9) return null;
      final byEast = (off.dy * b - off.dx * d) / area;
      final byNorth = (off.dx * c - off.dy * a) / area;
      final most = math.max(byEast.abs(), byNorth.abs());
      final share = most > 20 ? 20 / most : 1.0;
      turn = _GlobeTurn(
        turn.east + byEast * share,
        turn.north + byNorth * share,
      );
    }
    return null;
  }
}

/// How far a camera goes round the globe, in degrees.
class _GlobeTurn {
  const _GlobeTurn(this.east, this.north, [this.arc = 0]);

  factory _GlobeTurn.between(VmapCamera from, VmapCamera to) {
    final a = from.center, b = to.center;
    final east = normalBearing(b.longitude - a.longitude);
    final north = b.latitude - a.latitude;
    final middle = (a.latitude + b.latitude) / 2 * math.pi / 180;
    final across = east * math.cos(middle);
    return _GlobeTurn(east, north, math.sqrt(across * across + north * north));
  }

  /// The turn that moves the middle of the globe by [pixels].
  factory _GlobeTurn.byMiddle(
    VmapCamera camera,
    GroundView ground,
    Offset pixels,
  ) {
    final per = degreesPerPixel(ground);
    final b = camera.bearing * math.pi / 180;
    final down =
        pixels.dy / math.max(math.cos(camera.pitch * math.pi / 180), 0.3);
    final east = -(math.cos(b) * pixels.dx - math.sin(b) * down) * per;
    final north = (math.sin(b) * pixels.dx + math.cos(b) * down) * per;
    final narrow = math.cos(camera.center.latitude * math.pi / 180);
    return _GlobeTurn(
      east / math.max(narrow, 0.2),
      north,
      math.sqrt(east * east + north * north),
    );
  }

  final double east, north;

  /// The length of the way, in degrees of a great circle.
  final double arc;

  static double degreesPerPixel(GroundView ground) =>
      180 / math.pi / ground.view.globe!.radius;

  /// [camera], which sees [ground], turned by [share] of this. The globe
  /// keeps its size on the screen, as MapLibre keeps it: the zoom is that of
  /// a flat map at the latitude in the middle.
  VmapCamera applied(VmapCamera camera, GroundView ground, double share) {
    final view = ground.view;
    final lat = camera.center.latitude;
    final most = Globe.maxLatitude(
      view.worldSize * math.pow(2, Globe.zoomAdjustment(lat, 90)),
      view.width,
      view.height,
    );
    final to = (lat + north * share).clamp(-most, most).toDouble();
    return camera.copyWith(
      center: LatLng(to, normalBearing(camera.center.longitude + east * share)),
      zoom: camera.zoom + view.globeness * Globe.zoomAdjustment(lat, to),
    );
  }
}
