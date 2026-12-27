import 'dart:math' as math;
import 'dart:typed_data';

import '../camera/view.dart';
import '../render/globe_air.dart';
import '../style/expr.dart';
import '../style/style_model.dart';

/// The fog of a style's `sky` over flat ground or the globe, as MapLibre's
/// `drawFog` lays it: once, over the last layer that lies on the ground.
/// Raised ground has its own, in terrain.vert.
class GroundFog {
  GroundFog._(this.place, this.info);

  /// The fog of [sheet]'s sky as [view] sees it, or null where none shows. A
  /// style with a look of its own has haze in its place.
  static GroundFog? of(
    StyleSheet sheet,
    EvalContext context,
    MapView view,
    double devicePixelRatio,
  ) {
    final sky = sheet.sky;
    if (sky == null || sheet.look != null || view.pitch <= 60) return null;
    double number(Expr value, double otherwise) =>
        (asNumber(value(context)) ?? otherwise).toDouble();
    final ground = number(sky.fogGroundBlend, 0.5);
    if (ground >= 1) return null;
    final globe = view.globe;
    final share = globe?.transition ?? 0.0;
    var opacity = math.min((view.pitch - 60) / 10, 1.0);
    if (globe != null) {
      final high = GlobeAir.altitudeBlend(globe);
      final rim = (1 - high) * (1 - number(sky.atmosphereBlend, 0.8) * high);
      opacity *= 1 + (rim - 1) * share;
    }
    if (opacity <= 0) return null;

    final d = view.cameraToCenterDistance;
    final near = view.seaLevelDistance / d, far = view.farDistance / d;
    final reach = far / (far - near);
    final p = view.pitch * math.pi / 180;
    final slope = math.sin(p) / math.cos(p) / d;
    final (x: _, y: middle) = view.screenCenter;
    double closeness(double y) => 1 + (y - middle) * slope;
    double depth(double y) => reach * (1 - near * closeness(y));

    final b = view.unrolledBounds;
    var top = b.top, bottom = b.bottom;
    if (globe == null) {
      // The whole of the row the ground ends in, where a part of a pixel
      // would let the ground under it show as a line.
      final row = view.groundTopY * devicePixelRatio;
      final edge = view.roll == 0 ? row.floorToDouble() : row - 1;
      top = math.max(top, edge / devicePixelRatio);
      final starts = ((1 - ground / reach) / near - 1) / slope + middle;
      bottom = math.min(bottom, starts);
      if (bottom <= top) return null;
    }
    final w = view.width, h = view.height;
    List<double> clip(double x, double y) {
      final at = view.rolled(x, y);
      return [at.x / w * 2 - 1, 1 - at.y / h * 2];
    }

    // The depth the ground has in the frame's own pass, for what stands on it.
    final front = h / 50 / d;
    double buffered(double y) => globe != null
        ? 0
        : math.min(far / (far - front) * (1 - front * closeness(y)), 1);
    final [x0, y0] = clip(b.left, top);
    final [x1, y1] = clip(b.right, top);
    final [x2, y2] = clip(b.left, bottom);
    final z0 = buffered(top);

    List<double> tint(Expr color) {
      final c = Rgba.of(color(context)) ?? const Rgba(1, 1, 1, 1);
      return [c.r * c.a, c.g * c.a, c.b * c.a, c.a];
    }

    final rays = globe?.viewRays ?? List.filled(9, 0.0);
    final (cx, cy, cz) = globe?.viewCentre ?? (0.0, 0.0, 0.0);
    final (starts, ends) = globe == null
        ? (1.0, 2.0)
        : _range(d / globe.radius, p);
    return GroundFog._(
      Float32List.fromList([
        x0, y0, z0, 0, //
        x1 - x0, y1 - y0, 0, 0,
        x2 - x0, y2 - y0, buffered(bottom) - z0, 0,
        b.left / w * 2 - 1, 1 - top / h * 2,
        (b.right - b.left) / w * 2, (top - bottom) / h * 2,
        depth(top), depth(bottom), 0, 0,
      ]),
      Float32List.fromList([
        ...tint(sky.fogColor),
        ...tint(sky.horizonColor),
        ...tint(sky.skyColor),
        ...[ground, number(sky.horizonFogBlend, 0.8), opacity, share],
        ...[rays[0], rays[1], rays[2], 0, rays[3], rays[4], rays[5], 0],
        ...[rays[6], rays[7], rays[8], 0],
        ...[cx, cy, cz, globe?.radius ?? 0],
        ...[starts, ends, 1 - view.horizonY / h * 2],
        number(sky.skyHorizonBlend, 0.8),
      ]),
    );
  }

  /// MapLibre's `getGlobeFogRange`, from the map's middle to the horizon, for
  /// a camera [middle] of the globe's radii from the first.
  static (double, double) _range(double middle, double pitch) {
    final horizon = math.sqrt(middle * (middle + 2 * math.cos(pitch)));
    return middle < horizon ? (middle, horizon) : (horizon, 2 * horizon);
  }

  /// What fog.vert reads: where the fog lies on the screen.
  final Float32List place;

  /// What fog.frag reads: its colours and how it thickens.
  final Float32List info;
}
