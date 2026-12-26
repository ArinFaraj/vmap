import 'dart:math' as math;
import 'dart:typed_data';

/// What a hillshade layer lights its ground with, as MapLibre's hillshade
/// shader takes it: plain values, so a tile can be shaded off the UI isolate.
class ShadeLight {
  ShadeLight({
    required this.method,
    required this.intensity,
    this.north = 0,
    this.south = 0,
    required this.accent,
    required this.lights,
  });

  static const methods = [
    'standard',
    'combined',
    'igor',
    'multidirectional',
    'basic',
  ];

  /// An index into [methods].
  final int method;

  /// `hillshade-exaggeration`.
  final double intensity;

  /// The latitudes in degrees of the top and bottom edges of the tile, for
  /// [shadeSlopes]; a shader is told them for each piece it draws.
  final double north, south;

  /// The standard method's accent colour, premultiplied.
  final List<double> accent;

  /// Per light: its direction and altitude in radians, then its shadow and
  /// highlight colours, premultiplied.
  final List<double> lights;

  int get _count => lights.length ~/ 10;

  /// The most lights a shader takes, as many as MapLibre's own
  /// `multidirectional` has: their vectors and the rest are the sixteen every
  /// OpenGL ES 2 device has room for.
  static const mostInShader = 4;

  /// The light as `shaders/gpu/slope_light.glsl` reads it: how it shades, the
  /// accent, then for each of [mostInShader] lights where it shines from and
  /// its share of the colours.
  late final Float32List uniforms = () {
    final out = Float32List(8 + mostInShader * 12);
    final standard = method == 0;
    out[0] = method.toDouble();
    out[1] = standard ? (intensity * 2).clamp(0.0, 1.0) : intensity * 2;
    // Too near a half the curve is a straight line but for rounding.
    if (standard && (intensity - 0.5).abs() > 1e-3) {
      final base = 1.875 - intensity * 1.75;
      out[2] = math.log(base);
      out[3] = math.pi / 2 / (math.pow(base, math.pi / 2) - 1);
    }
    out.setAll(4, accent);
    final count = method == 3 ? math.min(_count, mostInShader) : 1;
    for (var l = 0; l < count; l++) {
      final azimuth = lights[l * 10], altitude = lights[l * 10 + 1];
      final flat = standard || method == 2 ? 1.0 : math.cos(altitude);
      final at = 8 + l * 12;
      out[at] = -math.cos(azimuth) * flat;
      out[at + 1] = -math.sin(azimuth) * flat;
      out[at + 2] = math.sin(altitude);
      for (var k = 0; k < 8; k++) {
        out[at + 4 + k] = lights[l * 10 + 2 + k] / count;
      }
    }
    return out;
  }();

  /// Whether [other] shades a tile the same.
  bool shadesAs(ShadeLight other) =>
      method == other.method &&
      intensity == other.intensity &&
      north == other.north &&
      south == other.south &&
      _same(accent, other.accent) &&
      _same(lights, other.lights);

  static bool _same(List<double> a, List<double> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  static double _mod(double x, double y) => x - y * (x / y).floorToDouble();

  static double _aspect(double dx, double dy) =>
      dx != 0 ? math.atan2(dy, -dx) : math.pi / 2 * (dy > 0 ? 1 : -1);

  void _mixInto(List<double> out, int light, int at, double by) {
    for (var k = 0; k < 4; k++) {
      out[k] += lights[light * 10 + at + k] * by;
    }
  }

  /// The colour, premultiplied, of ground sloping [dx] east and [dy] south
  /// per unit, into [out].
  void shade(double dx, double dy, List<double> out) {
    out.fillRange(0, 4, 0);
    switch (method) {
      case 1:
        final (sx, sy) = (dx * intensity * 2, dy * intensity * 2);
        final cang = math
            .acos(_lit(0, sx, sy).clamp(-1.0, 1.0))
            .clamp(0.0, math.pi / 2);
        final steep =
            math.atan(math.sqrt(sx * sx + sy * sy)) * 4 / math.pi / math.pi;
        _mixInto(out, 0, 2, cang * steep);
        _mixInto(out, 0, 6, (math.pi / 2 - cang) * steep);
      case 2:
        final (sx, sy) = (dx * intensity * 2, dy * intensity * 2);
        final aspect = _aspect(sx, sy);
        final azimuth = lights[0] + math.pi;
        final slope = math.atan(math.sqrt(sx * sx + sy * sy)) * 2 / math.pi;
        final facing =
            1 - (_mod((aspect + azimuth) / math.pi + 0.5, 2) - 1).abs();
        _mixInto(out, 0, 2, slope * facing);
        _mixInto(out, 0, 6, slope * (1 - facing));
      case 3:
        final (sx, sy) = (dx * intensity * 2, dy * intensity * 2);
        for (var l = 0; l < _count; l++) {
          final shade = _lit(l, sx, sy, multi: true).clamp(0.0, 1.0);
          if (shade > 0.5) {
            _mixInto(out, l, 6, (2 * shade - 1) / _count);
          } else {
            _mixInto(out, l, 2, (1 - 2 * shade) / _count);
          }
        }
      case 4:
        final (sx, sy) = (dx * intensity * 2, dy * intensity * 2);
        final shade = _lit(0, sx, sy).clamp(0.0, 1.0);
        if (shade > 0.5) {
          _mixInto(out, 0, 6, 2 * shade - 1);
        } else {
          _mixInto(out, 0, 2, 1 - 2 * shade);
        }
      default:
        _standard(dx, dy, out);
    }
  }

  /// How squarely light [l] falls on ground sloping [sx], [sy].
  double _lit(int l, double sx, double sy, {bool multi = false}) {
    final azimuth = lights[l * 10] + (multi ? 0 : math.pi);
    final altitude = lights[l * 10 + 1];
    final cosAz = multi ? -math.cos(azimuth) : math.cos(azimuth);
    final sinAz = multi ? -math.sin(azimuth) : math.sin(azimuth);
    final cosAlt = math.cos(altitude), sinAlt = math.sin(altitude);
    return (sinAlt - (sy * cosAz * cosAlt - sx * sinAz * cosAlt)) /
        math.sqrt(1 + sx * sx + sy * sy);
  }

  /// MapLibre's own method: an accent by steepness under a shadow or
  /// highlight by which way the ground faces.
  void _standard(double dx, double dy, List<double> out) {
    final azimuth = lights[0] + math.pi;
    final slope = math.atan(0.625 * math.sqrt(dx * dx + dy * dy));
    final aspect = _aspect(dx, dy);
    final base = 1.875 - intensity * 1.75;
    const most = math.pi / 2;
    final scaled = intensity != 0.5
        ? (math.pow(base, slope) - 1) / (math.pow(base, most) - 1) * most
        : slope;
    final strength = (intensity * 2).clamp(0.0, 1.0);
    final accentShare = (1 - math.cos(scaled)) * strength;
    final facing = (_mod((aspect + azimuth) / math.pi + 0.5, 2) - 1).abs();
    final shadeShare = math.sin(scaled) * strength;
    final shadeAlpha =
        (lights[5] + (lights[9] - lights[5]) * facing) * shadeShare;
    for (var k = 0; k < 4; k++) {
      final shade =
          (lights[2 + k] + (lights[6 + k] - lights[2 + k]) * facing) *
          shadeShare;
      out[k] = accent[k] * accentShare * (1 - shadeAlpha) + shade;
    }
  }
}

/// The light a piece of a tile's slopes is drawn under, and the latitudes in
/// degrees along the top and bottom of the piece.
typedef PieceShade = ({ShadeLight light, double north, double south});

/// The latitude in radians at the top of a picture [height] pixels tall whose
/// rows from [top] on, [rows] of them, are lit by [shade], and what the
/// picture's height adds to it.
(double, double) latitudesOver(
  PieceShade shade,
  double top,
  double rows,
  int height,
) {
  final north = shade.north * math.pi / 180;
  final perRow = (shade.south * math.pi / 180 - north) / rows;
  return (north - perRow * top, perRow * height);
}
