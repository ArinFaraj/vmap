import 'dart:math' as math;
import 'dart:typed_data';

import 'mercator.dart' as mercator;
import 'view.dart';

/// MapLibre's globe (`vertical_perspective_transform.ts`): the world on a
/// sphere seen from the camera a mercator view of the same centre, zoom,
/// bearing and pitch has. The sphere is the unit sphere, y to the north
/// pole and z through longitude 0 on the equator, scaled so the map's
/// middle is as many pixels to the metre as the flat map.
class Globe {
  Globe(this.view, {this.transition = 1, bool ownEdge = false})
    : hasOwnEdge = ownEdge && transition < 0.999 {
    final edge = mercator.latitudeAt(view.centerY);
    final asked = view.latitude ?? edge;
    final most = maxLatitude(view.worldSize, view.width, view.height);
    final latDeg = asked.abs() > mercator.maxLatitude
        ? asked.clamp(-most, most)
        : edge;
    _lat = latDeg * math.pi / 180;
    _lng = mercator.longitudeAt(view.centerX) * math.pi / 180;
    final top = 1 + view.groundElevation / earthRadius;
    radius = radiusAt(view.worldSize, latDeg) * top;
    lowest = view.isRaised
        ? (1 + math.min(0, view.groundElevation) / earthRadius) / top
        : 1;
    highest = view.isRaised
        ? math.max(1, (1 + view.groundHighest / earthRadius) / top)
        : 1;
    final w = view.width, h = view.height;
    final d = view.cameraToCenterDistance;
    final pitch = view.pitch * math.pi / 180;
    final bearing = view.bearing * math.pi / 180;
    final near = math.max(0.5, h / 50);
    final m = _perspective(view.fov, w / h, near, d + radius * 2);
    final (:x, :y) = view.screenCenter;
    m[8] = -(x - w / 2) * 2 / w;
    m[9] = (y - h / 2) * 2 / h;
    _unproject = _invert(m);
    _rotateZ(m, view.roll * math.pi / 180);
    _translate(m, 0, 0, -d);
    _rotateX(m, -pitch);
    _rotateZ(m, bearing);
    _translate(m, 0, 0, -radius);
    _rotateX(m, _lat);
    _rotateY(m, -_lng);
    _scale(m, radius);
    matrix = m;
    final c = Float64List(3)..[2] = d / radius;
    _rotVecX(c, pitch);
    _rotVecZ(c, -bearing);
    c[2] += 1;
    _rotVecX(c, -_lat);
    _rotVecY(c, _lng);
    camera = c;
    _bearing = bearing;
    _pitch = pitch;
    final sinLat = math.sin(_lat), cosLat = math.cos(_lat);
    final sinLng = math.sin(_lng), cosLng = math.cos(_lng);
    _middle = Float64List.fromList([sinLng * cosLat, sinLat, cosLng * cosLat]);
    _flatScale = view.worldSize / radius;
    _east = Float64List.fromList([cosLng, 0, -sinLng]);
    _north = Float64List.fromList([-sinLng * sinLat, cosLat, -cosLng * sinLat]);
  }

  final MapView view;

  /// How far along from the flat map to the globe: 1 is the globe.
  final double transition;

  late final double _lat, _lng, _bearing, _pitch;

  /// The map's middle on the unit sphere, and east and north of it.
  late final Float64List _middle, _east, _north;

  /// How long the flat map's world is on the unit sphere's scale.
  late final double _flatScale;

  /// Whether the map is still partly flat.
  bool get isBent => transition < 0.999;

  /// Whether a map that is partly flat ends where its own ground does. As
  /// MapLibre draws one it is cut near the edge of the whole globe, which is
  /// nearer, and only what lies far past that is hidden.
  final bool hasOwnEdge;
  late final Float64List _unproject;

  /// MapLibre's `getGlobeCenterInViewSpace`: the sphere's centre in pixels,
  /// the camera at the origin looking down negative z, before its roll.
  (double, double, double) get viewCentre => (
    0,
    -radius * math.sin(_pitch),
    -radius * math.cos(_pitch) - view.cameraToCenterDistance,
  );

  /// The view ray through clip point (x, y) is `x * a + y * b + c`, as
  /// MapLibre's atmosphere unprojects it; [a], [b], [c] in that order.
  List<double> get viewRays {
    final u = _unproject;
    return [u[0], u[1], u[2], u[4], u[5], u[6], u[12], u[13], u[14]];
  }

  /// MapLibre's `getSunPos`: the light at [position], distance, azimuth and
  /// polar angle in degrees, shining towards the camera's view space; held
  /// on the map unless [viewport].
  (double, double, double) sunAt(
    List<double> position, {
    required bool viewport,
  }) {
    final azimuth = (position[1] + 90) * math.pi / 180;
    final polar = position[2] * math.pi / 180;
    final r = position[0];
    final v = Float64List.fromList([
      -r * math.cos(azimuth) * math.sin(polar),
      -r * math.sin(azimuth) * math.sin(polar),
      -r * math.cos(polar),
    ]);
    if (!viewport) {
      _rotVecY(v, -_lng);
      _rotVecX(v, _lat);
      _rotVecZ(v, view.bearing * math.pi / 180);
      _rotVecX(v, -view.pitch * math.pi / 180);
    }
    return (v[0], v[1], v[2]);
  }

  /// The earth's radius in metres, as MapLibre has it.
  static const earthRadius = 6371008.8;

  /// How far from the globe's middle its sea level is, or the map's middle
  /// where that is lower, and the highest ground in view: 1 is the ground at
  /// the map's middle. Both 1 on a globe without hills.
  late final double lowest, highest;

  /// The sphere's radius in screen pixels, out to the ground at the map's
  /// middle.
  late final double radius;

  /// From the unit sphere to clip space, column-major.
  late final Float64List matrix;

  /// The camera on the unit sphere's scale.
  late final Float64List camera;

  /// MapLibre's clipping plane: what is in front of it is the side of the
  /// sphere the camera sees. With [hasOwnEdge] it goes through the
  /// ground's own [horizon] instead, which lies farther off than the sphere's.
  late final Float64List plane = hasOwnEdge
      ? horizon.plane
      : _clippingPlane(view.cameraToCenterDistance / radius, _pitch, _bearing);

  /// Where the ground of this map ends as the camera sees it.
  late final GlobeHorizon horizon = GlobeHorizon._(this);

  /// The point of the drawn ground at fractions [mx], [my] of the mercator
  /// world, on the unit sphere's scale: on the sphere, or as far from the flat
  /// map to it as the map is, as the shaders mix the two.
  (double, double, double) ground(double mx, double my) {
    final (x, y, z) = surface(mx, my);
    if (!isBent) return (x, y, z);
    final aside = mx - view.centerX;
    return _bent(
      x,
      y,
      z,
      (aside - aside.roundToDouble()) * _flatScale,
      (view.centerY - my) * _flatScale,
    );
  }

  (double, double, double) _bent(
    double x,
    double y,
    double z,
    double east,
    double north,
  ) {
    final a = transition, b = 1 - transition;
    return (
      x * a + (_middle[0] + _east[0] * east + _north[0] * north) * b,
      y * a + (_middle[1] + _east[1] * east + _north[1] * north) * b,
      z * a + (_middle[2] + _east[2] * east + _north[2] * north) * b,
    );
  }

  /// MapLibre's `getGlobeRadiusPixels`: larger towards the poles, so the
  /// map's middle keeps the flat map's scale.
  static double radiusAt(double worldSize, double latitude) =>
      worldSize /
      (2 * math.pi) /
      math.cos(math.min(latitude.abs(), mercator.maxLatitude) * math.pi / 180);

  /// MapLibre's `_getMaxLatitude`: how near a pole the centre may be on a
  /// world [worldSize] pixels across seen on a [width] by [height] screen.
  /// Past the flat map's edge there is no data, so the centre reaches the
  /// pole only while that cap fits on the screen, and eases back to the
  /// edge as it outgrows it.
  static double maxLatitude(double worldSize, double width, double height) {
    const edge = mercator.maxLatitude;
    const cap = (90 - edge) * math.pi / 180;
    final capPixels = radiusAt(worldSize, edge) * cap;
    final reach = math.min(width, height) / 2;
    final fade = ((capPixels - reach) / (reach * 4 - reach)).clamp(0.0, 1.0);
    final centrePixels = math.min(capPixels, reach) * (1 - fade);
    return edge + cap * centrePixels / capPixels * 180 / math.pi;
  }

  /// MapLibre's `getZoomAdjustment`: the zoom change that keeps the
  /// globe's size on screen as its centre moves from [from] to [to].
  static double zoomAdjustment(double from, double to) {
    double scale(double lat) =>
        math.cos(math.min(lat.abs(), mercator.maxLatitude) * math.pi / 180);
    return math.log(scale(to) / scale(from)) / math.ln2;
  }

  /// The point on the unit sphere at fractions [mx], [my] of the mercator
  /// world, as `projectToSphere`.
  static (double, double, double) surface(double mx, double my) {
    final lng = mx * 2 * math.pi + math.pi;
    final t = math.exp(math.pi - my * 2 * math.pi);
    final t2 = t * t;
    final sinLat = (t2 - 1) / (t2 + 1);
    final cosLat = 2 * t / (t2 + 1);
    return (math.sin(lng) * cosLat, sinLat, math.cos(lng) * cosLat);
  }

  /// Whether the unit sphere point [x], [y], [z] faces the camera. One that
  /// hills lift over the sphere does as long as the sphere is not in the way,
  /// as MapLibre's `isLineOfSightBlocked` has it.
  bool faces(double x, double y, double z) {
    if (plane[0] * x + plane[1] * y + plane[2] * z + plane[3] >= 0) return true;
    if (!view.isRaised) return false;
    final least = lowest * lowest;
    if (x * x + y * y + z * z <= least) return false;
    final cx = camera[0], cy = camera[1], cz = camera[2];
    final dx = x - cx, dy = y - cy, dz = z - cz;
    final t = (-(cx * dx + cy * dy + cz * dz) / (dx * dx + dy * dy + dz * dz))
        .clamp(0.0, 1.0);
    final ox = cx + dx * t, oy = cy + dy * t, oz = cz + dz * t;
    return ox * ox + oy * oy + oz * oz >= least;
  }

  /// The point [t] of the way along the line of sight through [rx], [ry], in
  /// pixels from where the camera looks before its roll, on the unit sphere's
  /// scale: 0 is the camera, 1 as far as the map's middle.
  (double, double, double) alongSight(double rx, double ry, double t) {
    final v = Float64List(3)
      ..[0] = rx * t / radius
      ..[1] = -ry * t / radius
      ..[2] = -view.cameraToCenterDistance * t / radius;
    _rotVecX(v, _pitch);
    _rotVecZ(v, -_bearing);
    _rotVecX(v, -_lat);
    _rotVecY(v, _lng);
    return (camera[0] + v[0], camera[1] + v[1], camera[2] + v[2]);
  }

  /// The unit sphere point [x], [y], [z] in pixels from the map's middle: to
  /// the east, to the north and up from the ground there.
  (double, double, double) fromMiddle(double x, double y, double z) {
    final v = Float64List(3)
      ..[0] = x
      ..[1] = y
      ..[2] = z;
    _rotVecY(v, -_lng);
    _rotVecX(v, _lat);
    return (v[0] * radius, v[1] * radius, (v[2] - 1) * radius);
  }

  /// How squarely the camera sees the ground at fractions [mx], [my] of the
  /// mercator world: 1 from straight above, 0 at the edge of the globe, less
  /// behind it.
  double facing(double mx, double my) {
    final (x, y, z) = surface(mx, my);
    if (!hasOwnEdge) {
      final dx = camera[0] - x, dy = camera[1] - y, dz = camera[2] - z;
      return (dx * x + dy * y + dz * z) /
          math.sqrt(dx * dx + dy * dy + dz * dz);
    }
    final (px, py, pz) = ground(mx, my);
    final dx = camera[0] - px, dy = camera[1] - py, dz = camera[2] - pz;
    // The ground's own slopes there, to the east and to the north, both per
    // unit of the mercator world's scale at the place.
    final level = math.sqrt(math.max(1 - y * y, 1e-12));
    final stretch = _flatScale / (2 * math.pi * level) * (1 - transition);
    final sx = z / level, sz = -x / level;
    final ex = sx * transition + _east[0] * stretch;
    final ey = _east[1] * stretch;
    final ez = sz * transition + _east[2] * stretch;
    final nx = -y * x / level * transition + _north[0] * stretch;
    final ny = level * transition + _north[1] * stretch;
    final nz = -y * z / level * transition + _north[2] * stretch;
    final ux = ey * nz - ez * ny;
    final uy = ez * nx - ex * nz;
    final uz = ex * ny - ey * nx;
    return (dx * ux + dy * uy + dz * uz) /
        math.sqrt(
          (dx * dx + dy * dy + dz * dz) * (ux * ux + uy * uy + uz * uz),
        );
  }

  /// Where [projectTo] put the last point, in logical pixels, its clip w,
  /// and whether it faces the camera.
  double outX = 0, outY = 0, outW = 1;
  bool outFaces = true;

  /// Projects the mercator world fractions [mx], [my] to the screen; the
  /// result is in [outX], [outY], [outW] and [outFaces].
  void projectTo(double mx, double my) {
    final (x, y, z) = surface(mx, my);
    projectSphere(x, y, z);
  }

  /// [projectTo] for a point on the unit sphere.
  void projectSphere(double x, double y, double z) {
    final m = matrix;
    final cx = m[0] * x + m[4] * y + m[8] * z + m[12];
    final cy = m[1] * x + m[5] * y + m[9] * z + m[13];
    final cw = m[3] * x + m[7] * y + m[11] * z + m[15];
    outW = cw;
    outX = (cx / cw + 1) / 2 * view.width;
    outY = (1 - cy / cw) / 2 * view.height;
    outFaces = faces(x, y, z);
  }

  /// Whether the ground fills the screen, with no sky around it.
  bool get fillsView {
    final MapView(:width, :height) = view;
    return [(0.0, 0.0), (width, 0.0), (0.0, height), (width, height)].every(
      (at) =>
          unproject(at.$1, at.$2) != null ||
          hasOwnEdge && horizon.holds(at.$1, at.$2),
    );
  }

  /// The mercator world fractions under screen point [sx], [sy], or null
  /// off the sphere.
  ({double x, double y})? unproject(double sx, double sy) {
    final inv = _inverse;
    final nx = sx / view.width * 2 - 1, ny = 1 - sy / view.height * 2;
    (double, double, double) at(double z) {
      final x = inv[0] * nx + inv[4] * ny + inv[8] * z + inv[12];
      final y = inv[1] * nx + inv[5] * ny + inv[9] * z + inv[13];
      final zz = inv[2] * nx + inv[6] * ny + inv[10] * z + inv[14];
      final w = inv[3] * nx + inv[7] * ny + inv[11] * z + inv[15];
      return (x / w, y / w, zz / w);
    }

    final (ax, ay, az) = at(0);
    final (bx, by, bz) = at(1);
    var dx = bx - ax, dy = by - ay, dz = bz - az;
    final len = math.sqrt(dx * dx + dy * dy + dz * dz);
    dx /= len;
    dy /= len;
    dz /= len;
    final ox = camera[0], oy = camera[1], oz = camera[2];
    final b = ox * dx + oy * dy + oz * dz;
    final c = ox * ox + oy * oy + oz * oz - 1;
    final disc = b * b - c;
    if (disc < 0) return null;
    final t = -b - math.sqrt(disc);
    if (t < 0) return null;
    return toWorld(ox + dx * t, oy + dy * t, oz + dz * t);
  }

  /// The mercator world fractions of unit sphere point [x], [y], [z].
  static ({double x, double y}) toWorld(double x, double y, double z) {
    final lat = math.asin(y.clamp(-1.0, 1.0)) * 180 / math.pi;
    final lng = math.atan2(x, z) * 180 / math.pi;
    return (x: mercator.worldX(lng), y: mercator.worldY(lat));
  }

  late final Float64List _inverse = _invert(matrix);

  /// The tiles that cover the side of the sphere in view, nearest first:
  /// MapLibre's `coveringTiles` for the globe, each tile at the zoom its
  /// distance from the camera asks for, no deeper than [maxZoom]. What is
  /// [standing] on a tile beside the view may reach into it, so those within
  /// the view's height and width are kept.
  List<CoverTile> cover({
    required int maxZoom,
    int minZoom = 0,
    double hold = 0,
    bool standing = false,
  }) => _covers[(maxZoom, minZoom, hold, standing)] ??= _cover(
    maxZoom,
    minZoom,
    hold,
    standing,
  );

  /// Each source of a frame covers the same view, most with the same zooms.
  final Map<(int, int, double, bool), List<CoverTile>> _covers = {};

  late final _Sight _sight = _Sight(this);

  List<CoverTile> _cover(int maxZoom, int minZoom, double hold, bool standing) {
    final out = <CoverTile>[];
    final zoom = view.zoom + hold;
    final centreDistance = view.cameraToCenterDistance / radius;
    final spread = math.max(0.5, math.cos(view.fov / 2));
    void visit(int z, int x, int y) {
      final far = _sight.of(z, x, y, standing: standing);
      if (z > 2 && far < 0) return;
      final nearest = far.abs();
      final wanted = math.max(
        0,
        (zoom +
                math.log(centreDistance / math.max(nearest, 1e-9) / spread) /
                    math.ln2)
            .floor(),
      );
      if (z >= maxZoom || z >= math.min(wanted, maxZoom) && z >= minZoom) {
        if (far < 0 && !_sight.meets(z, x, y)) return;
        // The copy of the world nearest the map's middle, which the ground is
        // laid out from where it is partly flat.
        final n = 1 << z;
        final copy = (view.centerX - (x + 0.5) / n).round();
        out.add((
          z: z,
          x: x + copy * n,
          y: y,
          distance: nearest * radius,
          over: math.max(z, wanted),
        ));
        return;
      }
      for (var j = 0; j < 2; j++) {
        for (var i = 0; i < 2; i++) {
          visit(z + 1, x * 2 + i, y * 2 + j);
        }
      }
    }

    visit(0, 0, 0);
    out.sort((a, b) => a.distance.compareTo(b.distance));
    return out;
  }

  Float64List _clippingPlane(double distance, double pitch, double bearing) {
    final toA = math.sin(pitch) * distance;
    final aToC = math.cos(pitch) * distance + 1;
    final toC = math.sqrt(toA * toA + aToC * aToC);
    final tangent = lowest * lowest / toC;
    final v = Float64List(3)
      ..[1] = -toA / toC
      ..[2] = aToC / toC;
    _rotVecZ(v, -bearing);
    _rotVecX(v, -_lat);
    _rotVecY(v, _lng);
    final len = math.sqrt(v[0] * v[0] + v[1] * v[1] + v[2] * v[2]);
    return Float64List.fromList([
      v[0] / len,
      v[1] / len,
      v[2] / len,
      -tangent / len,
    ]);
  }

  static Float64List _perspective(
    double fovy,
    double aspect,
    double near,
    double far,
  ) {
    final f = 1 / math.tan(fovy / 2);
    final nf = 1 / (near - far);
    return Float64List(16)
      ..[0] = f / aspect
      ..[5] = f
      ..[10] = far * nf
      ..[11] = -1
      ..[14] = far * near * nf;
  }

  static void _translate(Float64List m, double x, double y, double z) {
    for (var r = 0; r < 4; r++) {
      m[12 + r] += m[r] * x + m[4 + r] * y + m[8 + r] * z;
    }
  }

  static void _scale(Float64List m, double s) {
    for (var i = 0; i < 12; i++) {
      m[i] *= s;
    }
  }

  /// Post-multiplies by a rotation in the plane of columns [a] and [b].
  static void _rotate(Float64List m, int a, int b, double angle) {
    final s = math.sin(angle), c = math.cos(angle);
    for (var r = 0; r < 4; r++) {
      final ma = m[a * 4 + r], mb = m[b * 4 + r];
      m[a * 4 + r] = ma * c + mb * s;
      m[b * 4 + r] = mb * c - ma * s;
    }
  }

  static void _rotateX(Float64List m, double angle) => _rotate(m, 1, 2, angle);
  static void _rotateY(Float64List m, double angle) => _rotate(m, 2, 0, angle);
  static void _rotateZ(Float64List m, double angle) => _rotate(m, 0, 1, angle);

  static void _rotVec(Float64List v, int a, int b, double angle) {
    final s = math.sin(angle), c = math.cos(angle);
    final va = v[a], vb = v[b];
    v[a] = va * c - vb * s;
    v[b] = va * s + vb * c;
  }

  static void _rotVecX(Float64List v, double angle) => _rotVec(v, 1, 2, angle);
  static void _rotVecY(Float64List v, double angle) => _rotVec(v, 2, 0, angle);
  static void _rotVecZ(Float64List v, double angle) => _rotVec(v, 0, 1, angle);

  static Float64List _invert(Float64List a) {
    final a00 = a[0], a01 = a[1], a02 = a[2], a03 = a[3];
    final a10 = a[4], a11 = a[5], a12 = a[6], a13 = a[7];
    final a20 = a[8], a21 = a[9], a22 = a[10], a23 = a[11];
    final a30 = a[12], a31 = a[13], a32 = a[14], a33 = a[15];
    final b00 = a00 * a11 - a01 * a10, b01 = a00 * a12 - a02 * a10;
    final b02 = a00 * a13 - a03 * a10, b03 = a01 * a12 - a02 * a11;
    final b04 = a01 * a13 - a03 * a11, b05 = a02 * a13 - a03 * a12;
    final b06 = a20 * a31 - a21 * a30, b07 = a20 * a32 - a22 * a30;
    final b08 = a20 * a33 - a23 * a30, b09 = a21 * a32 - a22 * a31;
    final b10 = a21 * a33 - a23 * a31, b11 = a22 * a33 - a23 * a32;
    final det =
        b00 * b11 - b01 * b10 + b02 * b09 + b03 * b08 - b04 * b07 + b05 * b06;
    final d = 1 / det;
    return Float64List.fromList([
      (a11 * b11 - a12 * b10 + a13 * b09) * d,
      (a02 * b10 - a01 * b11 - a03 * b09) * d,
      (a31 * b05 - a32 * b04 + a33 * b03) * d,
      (a22 * b04 - a21 * b05 - a23 * b03) * d,
      (a12 * b08 - a10 * b11 - a13 * b07) * d,
      (a00 * b11 - a02 * b08 + a03 * b07) * d,
      (a32 * b02 - a30 * b05 - a33 * b01) * d,
      (a20 * b05 - a22 * b02 + a23 * b01) * d,
      (a10 * b10 - a11 * b08 + a13 * b06) * d,
      (a01 * b08 - a00 * b10 - a03 * b06) * d,
      (a30 * b04 - a31 * b02 + a33 * b00) * d,
      (a21 * b02 - a20 * b04 - a23 * b00) * d,
      (a11 * b07 - a10 * b09 - a12 * b06) * d,
      (a00 * b09 - a01 * b07 + a02 * b06) * d,
      (a31 * b01 - a30 * b03 - a32 * b00) * d,
      (a20 * b03 - a21 * b01 + a22 * b00) * d,
    ]);
  }
}

/// The edge of a globe that is partly flat, as its camera sees it: neither the
/// sphere's edge nor the flat map's horizon. It is found by walking away from
/// under the camera until the ground sinks out of sight, in many directions.
class GlobeHorizon {
  GlobeHorizon._(this._globe) {
    final view = _globe.view, c = _globe.camera;
    final far = math.sqrt(c[0] * c[0] + c[1] * c[1] + c[2] * c[2]);
    rim = math.asin(math.min(1 / far, 1));
    _down = [-c[0] / far, -c[1] / far, -c[2] / far];
    final (rx, ry, rz) = _turned(1, 0);
    _right = [rx, ry, rz];
    _ahead = [
      ry * _down[2] - rz * _down[1],
      rz * _down[0] - rx * _down[2],
      rx * _down[1] - ry * _down[0],
    ];
    _under = Globe.toWorld(-_down[0], -_down[1], -_down[2]);
    _level = math.sqrt(math.max(1 - _down[1] * _down[1], 0.01));
    _underTurns = (_under.x - view.centerX).roundToDouble();
    span = _spanInView();
    final flatEnd = _flatEnd(view);
    final ways = List.filled(steps + 1, 0.0),
        ends = List.filled(steps + 1, 0.0);
    for (var i = 0; i <= steps; i++) {
      final way = span * (2 * i / steps - 1);
      _walk(way, flatEnd);
      ways[i] = _way;
      ends[i] = _angle;
      _points.setRange(i * 3, i * 3 + 3, _at);
    }
    // Each walk ends a little to the side of where it set out for.
    var k = 0;
    for (var i = 0; i <= steps; i++) {
      final way = span * (2 * i / steps - 1);
      while (k < steps - 1 && ways[k + 1] < way) {
        k++;
      }
      final gap = ways[k + 1] - ways[k];
      final t = gap > 1e-9 ? (way - ways[k]) / gap : 0.0;
      angles[i] = ends[k] + (ends[k + 1] - ends[k]) * t.clamp(-1.0, 2.0);
    }
    plane = _planeThrough();
  }

  /// How many parts of [span] the edge is known at the ends of.
  static const steps = 31;

  final Globe _globe;

  /// The angle at the camera between the globe's middle and the sphere's edge.
  late final double rim;

  /// How far to either side of straight ahead [angles] goes, in radians about
  /// the line from the camera to the globe's middle.
  late final double span;

  /// The angle between the globe's middle and the ground's edge, from [span]
  /// to the left to [span] to the right.
  final Float64List angles = Float64List(steps + 1);

  /// [angles] at [way] from straight ahead.
  double angleAt(double way) {
    final at = ((way / span + 1) / 2 * steps).clamp(0.0, steps.toDouble());
    final i = math.min(at.floor(), steps - 1);
    return angles[i] + (angles[i + 1] - angles[i]) * (at - i);
  }

  /// [angles] for the shaders, at 25 even steps: eight times four, each four
  /// starting with the last of those before.
  Float64List get fours => Float64List.fromList([
    for (var four = 0; four < 8; four++)
      for (var i = 0; i < 4; i++) angleAt(span * ((four * 3 + i) / 12 - 1)),
  ]);

  /// Which way screen point [sx], [sy] is seen, as [angleAt] has it, and how
  /// far from straight down.
  (double, double) _aim(double sx, double sy) {
    final view = _globe.view;
    final (x: mx, y: my) = view.screenCenter;
    final r = view.roll * math.pi / 180, cosR = math.cos(r), sinR = math.sin(r);
    final x = (sx - mx) * cosR - (sy - my) * sinR;
    final y = -(sx - mx) * sinR - (sy - my) * cosR;
    final d = view.cameraToCenterDistance;
    final (_, cy, cz) = _globe.viewCentre;
    final far = math.sqrt(cy * cy + cz * cz);
    final ahead = (-y * cz - d * cy) / far;
    final angle = math.atan2(
      math.sqrt(x * x + ahead * ahead),
      (y * cy - d * cz) / far,
    );
    return (math.atan2(x, ahead), angle);
  }

  /// Whether screen point [sx], [sy] shows ground rather than sky.
  bool holds(double sx, double sy) {
    final (way, angle) = _aim(sx, sy);
    return angle < angleAt(way);
  }

  /// A place near the one seen at screen point [sx], [sy] past the sphere's
  /// edge, in fractions of the world, or null past this ground's.
  ({double x, double y})? under(double sx, double sy) {
    final (way, angle) = _aim(sx, sy);
    if (angle >= angleAt(way)) return null;
    _look(math.sin(way), math.cos(way), 0);
    var near = 0.0, off = math.pi;
    for (var i = 0; i < 24; i++) {
      final middle = (near + off) / 2;
      _look(math.sin(way), math.cos(way), middle);
      final sunk =
          _at[0] * plane[0] + _at[1] * plane[1] + _at[2] * plane[2] + plane[3];
      _outside || sunk < 0 || _angle > angle ? off = middle : near = middle;
    }
    _look(math.sin(way), math.cos(way), near);
    return Globe.toWorld(_at[0], _at[1], _at[2]);
  }

  /// [Globe.plane] for this ground, a little behind its edge at the most.
  late final Float64List plane;

  late final List<double> _down, _right, _ahead;
  final Float64List _points = Float64List(steps * 3 + 3);

  /// Where the last look at the ground was: its place on the unit sphere, the
  /// way there and the angle to it from the camera.
  final Float64List _at = Float64List(3);
  double _way = 0, _angle = 0, _depth = 0, _round = 0;

  (double, double, double) _turned(double right, double up) {
    final v = Float64List(3)
      ..[0] = right
      ..[1] = up;
    Globe._rotVecZ(v, -_globe._bearing);
    Globe._rotVecX(v, -_globe._lat);
    Globe._rotVecY(v, _globe._lng);
    return (v[0], v[1], v[2]);
  }

  /// All around where the screen shows the ground under the camera, else as far
  /// as its corners.
  double _spanInView() {
    final view = _globe.view, b = view.unrolledBounds;
    final (x: mx, y: my) = view.screenCenter;
    final d = view.cameraToCenterDistance;
    final (_, cy, cz) = _globe.viewCentre;
    final under = math.atan2(-cy, -cz);
    if (under - math.atan2(b.bottom - my, d) < 0.05) return math.pi;
    final sin = math.sin(under), cos = math.cos(under);
    var most = 0.0;
    for (final x in [b.left - mx, b.right - mx]) {
      for (final y in [my - b.top, my - b.bottom]) {
        most = math.max(most, math.atan2(x.abs(), y * cos + d * sin));
      }
    }
    return math.min(most * 1.05, math.pi);
  }

  /// How far off, along the line of sight, the ground ends that the curve of
  /// the globe does not hide: on the flat map where its sky starts.
  static double _flatEnd(MapView view) {
    if (view.pitch < 0.5) return double.infinity;
    final d = view.cameraToCenterDistance;
    final slope = math.tan(view.pitch * math.pi / 180) / d;
    final nearness = 1 + (view.skyY - view.screenCenter.y) * slope;
    return nearness <= 0
        ? double.infinity
        : d / nearness / math.max(1 - view.globeness, 1e-9);
  }

  /// Looks at the ground [reach] radians from under the camera: along a great
  /// circle where the map is mostly a globe, else along a straight line of the
  /// flat map, which near the poles go very different ways.
  void _look(double sin, double cos, double reach) {
    final view = _globe.view;
    double my;
    if (_globe.transition > 0.75) {
      final out = math.sin(reach), up = math.cos(reach);
      for (var i = 0; i < 3; i++) {
        _at[i] = _right[i] * sin * out + _ahead[i] * cos * out - _down[i] * up;
      }
      final to = Globe.toWorld(_at[0], _at[1], _at[2]);
      final aside = to.x - view.centerX;
      _east = aside - aside.roundToDouble();
      my = to.y;
    } else {
      final out = reach / (2 * math.pi) / _level;
      final b = _globe._bearing, sinB = math.sin(b), cosB = math.cos(b);
      final aside = _under.x + (sin * cosB + cos * sinB) * out - view.centerX;
      _east = aside - _underTurns;
      my = (_under.y - (cos * cosB - sin * sinB) * out).clamp(0.0, 1.0);
      final (x, y, z) = Globe.surface(view.centerX + _east, my);
      _at[0] = x;
      _at[1] = y;
      _at[2] = z;
    }
    _outside = my <= 1e-9 || my >= 1 - 1e-9 || _east.abs() > 0.5;
    final (px, py, pz) = _globe._bent(
      _at[0],
      _at[1],
      _at[2],
      _east * _globe._flatScale,
      (view.centerY - my) * _globe._flatScale,
    );
    final c = _globe.camera, m = _globe.matrix;
    final dx = px - c[0], dy = py - c[1], dz = pz - c[2];
    double along(List<double> v) => dx * v[0] + dy * v[1] + dz * v[2];
    final x = along(_right), y = along(_ahead), z = along(_down);
    _way = math.atan2(x, y);
    _angle = math.atan2(math.sqrt(x * x + y * y), z);
    final a = _globe.transition, o = _globe._middle;
    final back = 1 / a - 1;
    _round =
        (px + o[0] * back) * (c[0] + o[0] * back) +
        (py + o[1] * back) * (c[1] + o[1] * back) +
        (pz + o[2] * back) * (c[2] + o[2] * back) -
        1 / (a * a);
    _depth = m[3] * px + m[7] * py + m[11] * pz + m[15];
  }

  double _east = 0;
  bool _outside = false;

  /// Where on the flat map the camera stands, and a parallel's length there.
  late final ({double x, double y}) _under;
  late final double _level, _underTurns;

  /// Goes [way] from under the camera to the edge: to where the ground sinks
  /// out of sight, or to where [_past] ends it before.
  void _walk(double way, double flatEnd) {
    final sin = math.sin(way), cos = math.cos(way);
    const pace = 0.12;
    var last = 0.0, reach = 0.0, angle = 0.0;
    _look(sin, cos, 0);
    _from = _east;
    while (reach < math.pi) {
      angle = _angle;
      last = reach;
      reach += pace;
      _look(sin, cos, reach);
      if (_past(flatEnd)) {
        var near = last;
        for (var i = 0; i < 12; i++) {
          final middle = (near + reach) / 2;
          _look(sin, cos, middle);
          _past(flatEnd) ? reach = middle : near = middle;
        }
        reach = near;
        _look(sin, cos, reach);
        if (_angle >= angle && !_sinksAt(sin, cos, reach)) {
          _look(sin, cos, reach);
          return;
        }
        break;
      }
      _from = _east;
      if (_angle < angle) break;
    }
    const golden = 0.6180339887498949;
    var low = math.max(last - pace, 0.0), high = reach;
    var a = high - (high - low) * golden, b = low + (high - low) * golden;
    _look(sin, cos, a);
    var atA = _angle;
    _look(sin, cos, b);
    var atB = _angle;
    for (var i = 0; i < 12; i++) {
      if (atA > atB) {
        high = b;
        b = a;
        atB = atA;
        a = high - (high - low) * golden;
        _look(sin, cos, a);
        atA = _angle;
      } else {
        low = a;
        a = b;
        atA = atB;
        b = low + (high - low) * golden;
        _look(sin, cos, b);
        atB = _angle;
      }
    }
    _look(sin, cos, (low + high) / 2);
  }

  bool _sinksAt(double sin, double cos, double reach) {
    final angle = _angle;
    _look(sin, cos, reach - 1e-3);
    return _angle > angle;
  }

  double _from = 0;

  /// Whether the place last looked at is past the end of the flat map, or of
  /// the ball that bends as much as the ground does under the map's middle:
  /// towards the poles the ground sinks later than that or not at all.
  bool _past(double flatEnd) =>
      _depth > flatEnd || _outside || _round < 0 || (_east - _from).abs() > 0.5;

  /// The plane that comes nearest to the edge's places on the sphere: straight
  /// down plus a share of ahead and right, held back a little from leaning
  /// where the places say little about it.
  Float64List _planeThrough() {
    final s = List.generate(3, (_) => List.filled(4, 0.0));
    double of(int i, List<double> v) =>
        _points[i * 3] * v[0] +
        _points[i * 3 + 1] * v[1] +
        _points[i * 3 + 2] * v[2];
    for (var i = 0; i <= steps; i++) {
      final row = [of(i, _right), of(i, _ahead), 1.0, of(i, _down)];
      for (var r = 0; r < 3; r++) {
        for (var k = 0; k < 4; k++) {
          s[r][k] += row[r] * row[k];
        }
      }
    }
    s[0][0] += 0.3;
    s[1][1] += 0.3;
    for (var r = 0; r < 3; r++) {
      for (var o = r + 1; o < 3; o++) {
        final f = s[o][r] / s[r][r];
        for (var k = r; k < 4; k++) {
          s[o][k] -= s[r][k] * f;
        }
      }
    }
    final c = s[2][3] / s[2][2];
    final a = (s[1][3] - s[1][2] * c) / s[1][1];
    final r = (s[0][3] - s[0][1] * a - s[0][2] * c) / s[0][0];
    final n = [
      for (var i = 0; i < 3; i++) r * _right[i] + a * _ahead[i] - _down[i],
    ];
    var rest = c + 0.002;
    for (var i = 0; i <= steps; i++) {
      rest = math.max(rest, -of(i, n));
    }
    final long = math.sqrt(n[0] * n[0] + n[1] * n[1] + n[2] * n[2]);
    final most = long + math.max(rest, 0);
    return Float64List.fromList([
      n[0] / most,
      n[1] / most,
      n[2] / most,
      rest / most,
    ]);
  }
}

/// What a globe's camera sees of each tile, worked out once for all the
/// sources of a frame.
class _Sight {
  _Sight(this._globe)
    : _raised = _globe.view.isRaised && _globe.highest > _globe.lowest {
    final Globe(:highest, :lowest, :camera, :plane, :view) = _globe;
    final h = highest * highest, l = lowest * lowest;
    final far =
        camera[0] * camera[0] + camera[1] * camera[1] + camera[2] * camera[2];
    // A summit is seen as far past the sphere's edge as the sphere's edge is
    // seen from the summit.
    final beyond = math.sqrt(math.max((h - l) * (1 - l / far), 0));
    _lifts = [(highest, plane[3] + beyond), (lowest, plane[3])];
    for (var j = 0; j <= _samples; j++) {
      for (var i = 0; i <= _samples; i++) {
        final at = _globe.unproject(
          view.width * i / _samples,
          view.height * j / _samples,
        );
        if (at != null) _seen.add(at);
      }
    }
  }

  static const _samples = 4, _pole = (_samples + 1) * (_samples + 1);

  double get _width => _globe.view.width;
  double get _height => _globe.view.height;

  final Globe _globe;

  /// Whether ground above or below the middle's comes into view past the
  /// globe's edge or the screen's.
  final bool _raised;

  /// How far out the highest and the lowest ground is, and what is left of
  /// the clipping plane for each.
  late final List<(double, double)> _lifts;

  /// Where the screen meets the sphere: a tile far larger than the part of it
  /// in view can have none of its samples there.
  final List<({double x, double y})> _seen = [];

  // A tile's samples share their columns' longitudes and their rows'
  // latitudes, so each is worked out once, as [Globe.surface] does.
  final _sinLng = Float64List(_samples + 1),
      _cosLng = Float64List(_samples + 1);
  final _sinLat = Float64List(_samples + 1),
      _cosLat = Float64List(_samples + 1);
  final _seenAt = Float64List(_pole * 4 + 8);

  final Map<int, double> _known = {};
  final Map<int, bool> _met = {};

  static int _key(int z, int x, int y) => ((1 << z) + y) * (1 << z) * 2 + x;

  /// How far the nearest of the tile is from the camera, on the unit sphere's
  /// scale, and less than zero where none of it is in view.
  double of(int z, int x, int y, {bool standing = false}) =>
      _known[_key(z, x, y) * 2 + (standing ? 1 : 0)] ??= z > 2
      ? _look(z, x, y, standing)
      : _lookAtLarge(z, x, y);

  /// [_reaches], worked out once.
  bool meets(int z, int x, int y) => _met[_key(z, x, y)] ??= _reaches(z, x, y);

  /// Whether a large tile reaches the visible side though none of its
  /// sampled points does: finer samples settle it.
  bool _reaches(int z, int x, int y) {
    final n = 1 << z;
    const k = 32;
    final plane = _globe.plane;
    final (lift, left) = _lifts.first;
    final sinLng = Float64List(k + 1), cosLng = Float64List(k + 1);
    for (var i = 0; i <= k; i++) {
      final lng = (x + i / k) / n * 2 * math.pi + math.pi;
      sinLng[i] = math.sin(lng);
      cosLng[i] = math.cos(lng);
    }
    for (var j = 0; j <= k; j++) {
      final t = math.exp(math.pi - (y + j / k) / n * 2 * math.pi);
      final t2 = t * t;
      final sinLat = (t2 - 1) / (t2 + 1), cosLat = 2 * t / (t2 + 1);
      for (var i = 0; i <= k; i++) {
        final facing =
            plane[0] * sinLng[i] * cosLat +
            plane[1] * sinLat +
            plane[2] * cosLng[i] * cosLat;
        if (facing * lift + left >= 0) return true;
      }
    }
    return false;
  }

  /// From this zoom on a tile's edges are as good as straight on the screen
  /// between two of its samples, off by this share of its size.
  static const _flat = 6, _bulge = 0.01;

  double _look(int z, int x, int y, bool standing) {
    final (last, nearest) = _sample(z, x, y);
    return _inView(z, x, y, last, standing) ? nearest : -nearest;
  }

  bool _holdsSeen(int z, int x, int y) {
    final n = 1 << z;
    for (final p in _seen) {
      final tx = p.x * n - x, ty = p.y * n - y;
      if (tx >= 0 && tx <= 1 && ty >= 0 && ty <= 1) return true;
    }
    return false;
  }

  bool _inView(int z, int x, int y, int last, bool standing) {
    if (_holdsSeen(z, x, y)) return true;
    final n = 1 << z;
    final m = _globe.matrix, m12 = m[12], m13 = m[13], m15 = m[15];
    final Globe(:view, transition: round) = _globe;
    final size = view.worldSize / n;
    // The copy of the world nearest the middle.
    final around = ((x + 0.5) / n - view.centerX).roundToDouble() * n;
    // How far inside each side of the view, and over the globe's edge, the
    // farthest in is.
    var left = double.negativeInfinity, right = left, bottom = left, top = left;
    var facing = left;
    var behind = false;
    // What lies between the highest and the lowest ground is between them on
    // the screen too.
    final lifts = _raised ? 2 : 1;
    var to = 0;
    for (var k = 0; k < lifts; k++) {
      final lift = _raised ? _lifts[k].$1 : 1.0;
      final over = _raised ? _lifts[k].$2 : _globe.plane[3];
      final flat = round < 1 ? _flatClip : null;
      for (var at = 0; at < last; at++) {
        final from = at * 4;
        final faces = _seenAt[from] * lift + over;
        var cx = _seenAt[from + 1] * lift + m12;
        var cy = _seenAt[from + 2] * lift + m13;
        var w = _seenAt[from + 3] * lift + m15;
        if (flat != null && at < _pole) {
          // As the shaders lay it, between where the two maps do.
          final fx = (x + (at % (_samples + 1)) / _samples - around) * size;
          final fy = (y + (at ~/ (_samples + 1)) / _samples) * size;
          final fh = (lift - 1) * _globe.radius;
          final share = 1 - round;
          cx =
              cx * round +
              (flat[0] * fx + flat[3] * fy + flat[6] * fh + flat[9]) * share;
          cy =
              cy * round +
              (flat[1] * fx + flat[4] * fy + flat[7] * fh + flat[10]) * share;
          w =
              w * round +
              (flat[2] * fx + flat[5] * fy + flat[8] * fh + flat[11]) * share;
        }
        if (faces >= 0 && cx <= w && -cx <= w && cy <= w && -cy <= w) {
          return true;
        }
        if (faces > facing) facing = faces;
        if (w + cx > left) left = w + cx;
        if (w - cx > right) right = w - cx;
        if (w + cy > bottom) bottom = w + cy;
        if (w - cy > top) top = w - cy;
        behind |= w <= 0;
        _clip[to++] = cx;
        _clip[to++] = cy;
        _clip[to++] = w;
      }
    }
    // How far the sphere rises over the samples between them, at most.
    final rise =
        (1 - math.cos(math.pi / 2 / n * math.sqrt1_2)) *
        (_raised ? _lifts.first.$1 : 1);
    if (facing < -rise) return false;
    final sides = _sides;
    if (left < -rise * sides[0] ||
        right < -rise * sides[1] ||
        bottom < -rise * sides[2] ||
        top < -rise * sides[3]) {
      return false;
    }
    // Where a tile that reaches behind the camera is on the screen says
    // nothing.
    if (!behind && z >= _flat && !standing && _isBeside(lifts, last)) {
      return false;
    }
    return facing >= 0 || meets(z, x, y);
  }

  /// The samples of the tile being looked at in clip space, each its x, y and
  /// w, one lift after another.
  final _clip = Float64List((_pole + 2) * 2 * 3);

  /// The flat map's way from world pixels and a height to clip space, its x, y
  /// and w for each and for where they start.
  late final Float64List _flatClip = () {
    final view = _globe.view;
    final x = view.centerX * view.worldSize, y = view.centerY * view.worldSize;
    final far = view.cameraToCenterDistance, step = far / 16;
    (double, double, double) at(double x, double y, double h) {
      view.projectFlat(x, y, h);
      final w = view.outDepth * far;
      return (
        (view.outX / view.width * 2 - 1) * w,
        (1 - view.outY / view.height * 2) * w,
        w,
      );
    }

    final (ox, oy, ow) = at(x, y, 0);
    final out = Float64List(12);
    for (final (i, (px, py, pw)) in [
      at(x + step, y, 0),
      at(x, y + step, 0),
      at(x, y, step),
    ].indexed) {
      out
        ..[i * 3] = (px - ox) / step
        ..[i * 3 + 1] = (py - oy) / step
        ..[i * 3 + 2] = (pw - ow) / step;
    }
    return out
      ..[9] = ox - out[0] * x - out[3] * y
      ..[10] = oy - out[1] * x - out[4] * y
      ..[11] = ow - out[2] * x - out[5] * y;
  }();

  /// Whether the edges of the tile in [_clip] are all beside the screen, as at
  /// the corners of a turned map.
  bool _isBeside(int lifts, int last) {
    final halfWidth = _width / 2, halfHeight = _height / 2;
    final points = <WorldPoint>[];
    var minX = double.infinity, maxX = double.negativeInfinity;
    var minY = double.infinity, maxY = double.negativeInfinity;
    for (var at = 0; at < last * lifts; at++) {
      final sample = at % last;
      final i = sample % (_samples + 1), j = sample ~/ (_samples + 1);
      if (i > 0 && i < _samples && j > 0 && j < _samples) continue;
      final w = _clip[at * 3 + 2];
      final sx = (_clip[at * 3] / w + 1) * halfWidth;
      final sy = (1 - _clip[at * 3 + 1] / w) * halfHeight;
      minX = math.min(minX, sx);
      maxX = math.max(maxX, sx);
      minY = math.min(minY, sy);
      maxY = math.max(maxY, sy);
      points.add((x: sx, y: sy));
    }
    final room = 1 + (maxX - minX + maxY - minY) * _bulge;
    final hull = MapView.hullOf(points);
    for (var i = 0; i < hull.length; i++) {
      final a = hull[i], b = hull[(i + 1) % hull.length];
      final dx = b.x - a.x, dy = b.y - a.y;
      // How far inside the edge the screen's corners are, at most.
      final most =
          dy * a.x -
          dx * a.y +
          math.max(0, dx * _height) +
          math.max(0, -dy * _width);
      if (most < -room * math.sqrt(dx * dx + dy * dy)) return true;
    }
    return false;
  }

  /// How much what is inside each side of the view grows a unit of the sphere.
  late final List<double> _sides = [
    for (final (row, sign) in [(0, 1), (0, -1), (1, 1), (1, -1)])
      () {
        final m = _globe.matrix;
        double part(int c) => m[c * 4 + 3] + sign * m[c * 4 + row];
        final x = part(0), y = part(1), z = part(2);
        return math.sqrt(x * x + y * y + z * z);
      }(),
  ];

  /// Puts where the tile's samples are, before any lift, in [_seenAt]. Gives
  /// how many there are and how far the nearest is from the camera.
  // Plain loops: a closure's doubles would each be an object.
  (int, double) _sample(int z, int x, int y) {
    final n = 1 << z;
    final m = _globe.matrix, p = _globe.plane, c = _globe.camera;
    final cx = c[0], cy = c[1], cz = c[2];
    for (var i = 0; i <= _samples; i++) {
      final lng = (x + i / _samples) / n * 2 * math.pi + math.pi;
      _sinLng[i] = math.sin(lng);
      _cosLng[i] = math.cos(lng);
      final t = math.exp(math.pi - (y + i / _samples) / n * 2 * math.pi);
      final t2 = t * t;
      _sinLat[i] = (t2 - 1) / (t2 + 1);
      _cosLat[i] = 2 * t / (t2 + 1);
    }
    // As MapLibre's: a tile at the world's edge reaches on to its pole.
    final north = y == 0, south = y == n - 1;
    final last = _pole + (north ? 1 : 0) + (south ? 1 : 0);
    final bent = _globe.isBent;
    final t = _globe.transition, flat = 1 - t;
    final middle = _globe._middle, east = _globe._east, north3 = _globe._north;
    final scale = _globe._flatScale, view = _globe.view;
    var aside = (x + 0.5) / n - view.centerX;
    aside = x / n - view.centerX - aside.roundToDouble();
    final down = view.centerY - y / n;
    var nearest = double.infinity;
    for (var at = 0; at < last; at++) {
      double px, py, pz;
      if (at < _pole) {
        final i = at % (_samples + 1), j = at ~/ (_samples + 1);
        px = _sinLng[i] * _cosLat[j];
        py = _sinLat[j];
        pz = _cosLng[i] * _cosLat[j];
      } else {
        px = pz = 0;
        py = north && at == _pole ? 1 : -1;
      }
      _seenAt[at * 4] = p[0] * px + p[1] * py + p[2] * pz;
      _seenAt[at * 4 + 1] = m[0] * px + m[4] * py + m[8] * pz;
      _seenAt[at * 4 + 2] = m[1] * px + m[5] * py + m[9] * pz;
      _seenAt[at * 4 + 3] = m[3] * px + m[7] * py + m[11] * pz;
      if (bent && at < _pole) {
        final i = at % (_samples + 1), j = at ~/ (_samples + 1);
        final e = (aside + i / _samples / n) * scale * flat;
        final s = (down - j / _samples / n) * scale * flat;
        px = px * t + middle[0] * flat + east[0] * e + north3[0] * s;
        py = py * t + middle[1] * flat + east[1] * e + north3[1] * s;
        pz = pz * t + middle[2] * flat + east[2] * e + north3[2] * s;
      }
      final dx = px - cx, dy = py - cy, dz = pz - cz;
      final d = dx * dx + dy * dy + dz * dz;
      if (d < nearest) nearest = d;
    }
    return (last, math.sqrt(nearest));
  }

  double _lookAtLarge(int z, int x, int y) {
    final (last, nearest) = _sample(z, x, y);
    if (_holdsSeen(z, x, y)) return nearest;
    for (var k = 0; k < (_raised ? 3 : 1); k++) {
      final lift = k == 0 ? 1.0 : _lifts[k - 1].$1;
      final over = k == 0 ? _globe.plane[3] : _lifts[k - 1].$2;
      for (var at = 0; at < last * 4; at += 4) {
        if (_seenAt[at] * lift + over >= 0) return nearest;
      }
    }
    return -nearest;
  }
}
