import 'dart:math' as math;
import 'dart:typed_data';

import '../camera/globe.dart';
import '../camera/view.dart';
import '../style/color.dart';
import '../style/look.dart';
import '../style/style_model.dart';

/// The globe's sky and the air around it, as MapLibre's `drawSky` and
/// `drawAtmosphere` draw them: what the GPU's shaders read of each.
class GlobeAir {
  GlobeAir._(this.sky, this.air, {required this.isOver});

  /// The air of [view]'s globe, [blend] of it, lit by [light], and its sky:
  /// [top] above, turning to [low] over [band] logical pixels above the flat
  /// map's horizon or the globe's rim, faded where the air is drawn. With
  /// a [look] of the style's own the air can be an even blue rim, and over flat
  /// ground a map that is partly flat has the sky laid over the ground, which
  /// it cuts at its edge, and the flat map's [haze] before it.
  factory GlobeAir(
    MapView view, {
    required Rgba top,
    required Rgba low,
    required double band,
    required double blend,
    required ExtrusionLight light,
    MapLook? look,
    Rgba? haze,
  }) {
    final globe = view.globe!;
    final (cx, cy, cz) = globe.viewCentre;
    final rays = globe.viewRays;
    final share = blend * altitudeBlend(globe);
    final roll = view.roll * math.pi / 180;
    final (x: middleX, y: middleY) = view.screenCenter;
    List<double> of(Rgba c) => [c.r * c.a, c.g * c.a, c.b * c.a, c.a];
    final [ax, ay, az, bx, by, bz, ox, oy, oz] = rays;
    final turn = [math.cos(roll), math.sin(roll), middleX, middleY];
    final bent = globe.hasOwnEdge;
    final edge = bent
        ? globe.horizon.angles
        : Float64List(GlobeHorizon.steps + 1);
    final span = bent ? globe.horizon.span : 0.0;
    final over = bent && !view.isRaised;
    // The cosine of how far from straight down all is ground.
    final deep = bent ? math.cos(edge.reduce(math.min) - 0.03) : 2.0;
    final d = view.cameraToCenterDistance;
    final ball = globe.radius / globe.transition;
    final pitch = view.pitch * math.pi / 180;
    final sky = Float32List.fromList([
      ...[ax, ay, az, deep, bx, by, bz, 0],
      ...[ox, oy, oz, view.cameraToCenterDistance],
      ...[cx, cy, cz, globe.radius],
      ...of(top),
      ...of(low),
      ...[view.horizonY, band, globe.transition, share],
      ...[view.width, view.height, view.isRaised ? 1 : 0, over ? 1 : 0],
      ...turn,
      ...[haze?.r ?? 0, haze?.g ?? 0, haze?.b ?? 0],
      (look?.hazeAt(view.pitch) ?? 0) * (1 - globe.transition),
      ...[span, look?.hazeFrom ?? 0, look?.hazeTo ?? 1, look == null ? 0 : 1],
      ...[0, -ball * math.sin(pitch), -ball * math.cos(pitch) - d],
      d * (d + 2 * ball * math.cos(pitch)),
      ...edge,
    ]);
    final amount = share * globe.transition;
    if (amount <= 0) return GlobeAir._(sky, null, isOver: over);
    final (sx, sy, sz) = globe.sunAt(light.position, viewport: light.viewport);
    return GlobeAir._(
      sky,
      Float32List.fromList([
        ...[ax, ay, az, 0, bx, by, bz, 0, ox, oy, oz, 0],
        ...[sx, sy, sz, 0],
        ...[cx, cy, cz, globe.radius],
        ...[amount.clamp(0, 1).toDouble(), look?.thinRim ?? false ? 1 : 0],
        ...[view.width, view.height],
        ...turn,
        ...[span, 0, 0, 0],
        ...edge,
      ]),
      isOver: over,
    );
  }

  /// The uniforms of the shader that fills the screen with sky, under the
  /// globe or, with [isOver], over its ground and under the names.
  final Float32List sky;
  final bool isOver;

  /// The uniforms of the shader that lays the air over the map, or null
  /// where none of it shows.
  final Float32List? air;

  /// MapLibre's `getAtmosphereAltitudeBlend`: none inside the air, all of
  /// it from ten times its height.
  static double altitudeBlend(Globe globe) {
    final (cx, cy, cz) = globe.viewCentre;
    final altitude = math.sqrt(cx * cx + cy * cy + cz * cz) - globe.radius;
    final height = globe.radius * 100000 / 6371000;
    final x = ((altitude - height) / (9 * height)).clamp(0, 1).toDouble();
    return x * x * (3 - 2 * x);
  }
}
