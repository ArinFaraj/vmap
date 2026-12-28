import 'dart:math' as math;
import 'dart:typed_data';

import '../camera/globe.dart';
import '../camera/view.dart';
import '../style/color.dart';
import '../style/style_model.dart';

/// The globe's sky and the air around it, as MapLibre's `drawSky` and
/// `drawAtmosphere` draw them: what the GPU's shaders read of each.
class GlobeAir {
  GlobeAir._(this.sky, this.air);

  /// The air of [view]'s globe, [blend] of it, lit by [light], and its sky:
  /// [top] above, turning to [low] over [band] logical pixels above the flat
  /// map's horizon or the globe's rim, faded where the air is drawn. With
  /// [thin] the air is an even blue rim.
  factory GlobeAir(
    MapView view, {
    required Rgba top,
    required Rgba low,
    required double band,
    required double blend,
    required ExtrusionLight light,
    bool thin = false,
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
    final sky = Float32List.fromList([
      ...[ax, ay, az, 0, bx, by, bz, 0],
      ...[ox, oy, oz, view.cameraToCenterDistance],
      ...[cx, cy, cz, globe.radius],
      ...of(top),
      ...of(low),
      ...[view.horizonY, band, globe.transition, share],
      ...[view.width, view.height, view.isRaised ? 1 : 0, 0],
      ...turn,
    ]);
    final amount = share * globe.transition;
    if (amount <= 0) return GlobeAir._(sky, null);
    final (sx, sy, sz) = globe.sunAt(light.position, viewport: light.viewport);
    return GlobeAir._(
      sky,
      Float32List.fromList([
        ...[ax, ay, az, 0, bx, by, bz, 0, ox, oy, oz, 0],
        ...[sx, sy, sz, 0],
        ...[cx, cy, cz, globe.radius],
        ...[amount.clamp(0, 1).toDouble(), thin ? 1 : 0],
        ...[view.width, view.height],
        ...turn,
      ]),
    );
  }

  /// The uniforms of the shader that fills the screen with sky, under the
  /// globe.
  final Float32List sky;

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
