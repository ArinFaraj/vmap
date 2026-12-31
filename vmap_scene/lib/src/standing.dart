import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:vector_math/vector_math_64.dart';
import 'package:vmap/custom_layer.dart';

import 'layer.dart';

/// The places of a model that a frame shows, as the shaders read them.
class Standing {
  Standing() : count = 0, shaded = 0;

  /// One model that covers nothing of the screen.
  Standing.nowhere() : count = 1, shaded = 1;

  /// To the screen, sixteen numbers; the sun, the way up and the eye as the
  /// model sees them, three each; its tint, four; its height over the ground,
  /// its shadow's and its scale, three.
  static const floats = 32;

  Float32List _floats = Float32List(floats * 16);
  Float32List _sorted = Float32List(0);

  /// How many are in view, and how many of those, the first, are large enough
  /// on the screen for a shadow to be seen.
  int count, shaded;

  ByteData get bytes => ByteData.sublistView(_floats, 0, count * floats);

  /// Those in view, in the order they are drawn: what puts them in it, where
  /// they lay before, which of the places each is and its size in pixels.
  final List<({double key, int slot, int place, double pixels})> order = [];

  /// The numbers of the model drawn [at]: the sun and the way up as it sees
  /// them.
  (Vector3 sun, Vector3 up) skyOf(int at) => (
    Vector3.array(_floats, at * floats + 16),
    Vector3.array(_floats, at * floats + 19),
  );

  static const _shadowPixels = 5.0, _leastPixels = 0.4;

  /// Finds which of [places] are in view, for a model inside the ball round
  /// [middle]. The large ones come first, or, with [farFirst], the far ones.
  void stand(
    List<VmapModelPlace> places,
    VmapCustomFrame frame,
    Vector3 middle,
    double radius, {
    bool farFirst = false,
  }) {
    count = shaded = 0;
    order.clear();
    if (_floats.length < places.length * floats) {
      _floats = Float32List(places.length * floats * 5 ~/ 4);
    }
    final half = frame.size.height * frame.pixelRatio / 2;
    final sun = frame.sunDirection;
    final sunUp = Vector3.zero(), up = Vector3.zero();
    ui.Color? tint;
    var red = 1.0, green = 1.0, blue = 1.0;
    for (final (i, place) in places.indexed) {
      final clip = frame.matrixAt(place.place, height: place.height);
      if (clip == null) continue;
      final turn = turnOf(place);
      final scale = place.scale;
      final m = clip.storage, t = turn.storage;
      // The place's own axes to the model's: to the east, the north and up.
      for (var row = 0; row < 4; row++) {
        final e = m[row], n = m[row + 4], u = m[row + 8];
        for (var c = 0; c < 3; c++) {
          m[row + c * 4] =
              (e * t[c * 3] + n * t[c * 3 + 1] + u * t[c * 3 + 2]) * scale;
        }
      }
      final pixels = _sizeInView(m, middle, radius, half);
      if (pixels < _leastPixels) continue;
      sunUp.setFrom(sun);
      up.setValues(0, 0, 1);
      turn
        ..transposeMultiplied(sunUp)
        ..transposeMultiplied(up);
      final at = count * floats;
      for (var k = 0; k < 16; k++) {
        _floats[at + k] = m[k];
      }
      _put(at + 16, sunUp);
      _put(at + 19, up);
      _put(at + 22, eyeOf(m));
      if (!identical(place.tint, tint)) {
        tint = place.tint;
        red = _linear(tint.r);
        green = _linear(tint.g);
        blue = _linear(tint.b);
      }
      _floats
        ..[at + 25] = red
        ..[at + 26] = green
        ..[at + 27] = blue
        ..[at + 28] = place.tint.a
        ..[at + 29] = place.height / scale
        ..[at + 30] = shadowLift / scale
        ..[at + 31] = scale;
      order.add((
        key: farFirst
            ? -(m[3] * middle.x + m[7] * middle.y + m[11] * middle.z + m[15])
            : -pixels,
        slot: count,
        place: i,
        pixels: pixels,
      ));
      if (pixels >= _shadowPixels) shaded++;
      count++;
    }
    if (farFirst && shaded > 0) shaded = count;
    if (farFirst || shaded > 0 && shaded < count) _sort();
  }

  /// How far over the ground a shadow is drawn, in metres.
  static const shadowLift = 0.05;

  void _sort() {
    order.sort((a, b) => a.key.compareTo(b.key));
    if (_sorted.length < _floats.length) {
      _sorted = Float32List(_floats.length);
    }
    for (var i = 0; i < count; i++) {
      final from = order[i].slot * floats;
      _sorted.setRange(i * floats, (i + 1) * floats, _floats, from);
    }
    final spare = _floats;
    _floats = _sorted;
    _sorted = spare;
  }

  void _put(int at, Vector3 v) => _floats
    ..[at] = v.x
    ..[at + 1] = v.y
    ..[at + 2] = v.z;

  static double _linear(double part) => math.pow(part, 2.2).toDouble();

  /// The radius of the ball on the screen in pixels, or zero where it is out
  /// of view.
  static double _sizeInView(
    Float64List m,
    Vector3 middle,
    double radius,
    double half,
  ) {
    final x = middle.x, y = middle.y, z = middle.z;
    double at(int row) =>
        m[row] * x + m[row + 4] * y + m[row + 8] * z + m[row + 12];
    double long(double a, double b, double c) =>
        math.sqrt(a * a + b * b + c * c);
    final w = at(3);
    if (w + radius * long(m[3], m[7], m[11]) <= 0) return 0;
    for (var row = 0; row < 2; row++) {
      final p = at(row);
      for (final side in const [-1, 1]) {
        final reach = long(
          m[3] + side * m[row],
          m[7] + side * m[row + 4],
          m[11] + side * m[row + 8],
        );
        // Its shadow may be in view where it is not.
        if (w + side * p < -reach * radius * 3) return 0;
      }
    }
    if (w <= 0) return half;
    return radius * long(m[1], m[5], m[9]) / w * half;
  }

  /// The place that [m] takes to a w, an x and a y of zero: the camera.
  static Vector3 eyeOf(Float64List m) {
    final ax = m[0], ay = m[4], az = m[8], ad = m[12];
    final bx = m[1], by = m[5], bz = m[9], bd = m[13];
    final cx = m[3], cy = m[7], cz = m[11], cd = m[15];
    final x = by * cz - bz * cy, y = bz * cx - bx * cz, z = bx * cy - by * cx;
    final whole = ax * x + ay * y + az * z;
    if (whole == 0) return Vector3(0, 0, 1);
    return Vector3(
      x * ad + (cy * az - cz * ay) * bd + (ay * bz - az * by) * cd,
      y * ad + (cz * ax - cx * az) * bd + (az * bx - ax * bz) * cd,
      z * ad + (cx * ay - cy * ax) * bd + (ax * by - ay * bx) * cd,
    )..scale(-1 / whole);
  }

  /// From a model's axes, x to its left, y up and z ahead, to the map's.
  static Matrix3 turnOf(VmapModelPlace place) {
    const degree = math.pi / 180;
    final heading = place.heading * degree;
    final sh = math.sin(heading), ch = math.cos(heading);
    if (place.pitch == 0 && place.roll == 0) {
      return Matrix3(-ch, sh, 0, 0, 0, 1, sh, ch, 0);
    }
    final pitch = place.pitch * degree, roll = place.roll * degree;
    final sp = math.sin(pitch), cp = math.cos(pitch);
    final sr = math.sin(roll), cr = math.cos(roll);
    final ahead = Vector3(sh * cp, ch * cp, sp);
    final level = Vector3(-ch, sh, 0);
    final over = ahead.cross(level);
    final left = level * cr + over * sr;
    final up = over * cr - level * sr;
    return Matrix3.columns(left, up, ahead);
  }
}

extension on Matrix3 {
  /// Turns [v] back, as this only turns.
  void transposeMultiplied(Vector3 v) {
    final s = storage, x = v.x, y = v.y, z = v.z;
    v.setValues(
      s[0] * x + s[1] * y + s[2] * z,
      s[3] * x + s[4] * y + s[5] * z,
      s[6] * x + s[7] * y + s[8] * z,
    );
  }
}
