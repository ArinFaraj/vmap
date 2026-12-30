import 'dart:math' as math;
import 'dart:typed_data';

import 'globe.dart';

/// A point in world pixels: the world is [MapView.worldSize] pixels wide,
/// x east from 180 west, y south from the top.
typedef WorldPoint = ({double x, double y});

/// Padding in pixels from each edge of the screen, as MapLibre's
/// `PaddingOptions` names them.
class EdgeInsets2 {
  const EdgeInsets2({
    this.top = 0,
    this.bottom = 0,
    this.left = 0,
    this.right = 0,
  });

  static const EdgeInsets2 zero = EdgeInsets2();

  final double top, bottom, left, right;

  EdgeInsets2 copyWith({
    double? top,
    double? bottom,
    double? left,
    double? right,
  }) => EdgeInsets2(
    top: top ?? this.top,
    bottom: bottom ?? this.bottom,
    left: left ?? this.left,
    right: right ?? this.right,
  );

  /// The blend from [a] to [b], which is how a flight to new padding moves
  /// it (`EdgeInsets.interpolate`).
  static EdgeInsets2 lerp(EdgeInsets2 a, EdgeInsets2 b, double t) =>
      EdgeInsets2(
        top: a.top + (b.top - a.top) * t,
        bottom: a.bottom + (b.bottom - a.bottom) * t,
        left: a.left + (b.left - a.left) * t,
        right: a.right + (b.right - a.right) * t,
      );

  @override
  bool operator ==(Object other) =>
      other is EdgeInsets2 &&
      other.top == top &&
      other.bottom == bottom &&
      other.left == left &&
      other.right == right;

  @override
  int get hashCode => Object.hash(top, bottom, left, right);

  @override
  String toString() =>
      'EdgeInsets2(${top.toInt()}, ${bottom.toInt()}, '
      '${left.toInt()}, ${right.toInt()})';
}

/// A tile picked by [MapView.cover], with the zoom its distance from the
/// camera asks for.
/// A tile in view, [over] the zoom its distance asks for, which is deeper
/// than [z] where the source has no deeper tiles: MapLibre's overscaled
/// zoom.
typedef CoverTile = ({int z, int x, int y, double distance, int over});

/// Where the camera is and what it sees, in MapLibre's conventions: tiles
/// are 512 pixels at zoom 0, the camera stands
/// [cameraToCenterDistance] from the centre, and pitch tilts the ground
/// away from the viewer about the screen's centre.
class MapView {
  MapView({
    required this.centerX,
    required this.centerY,
    required this.zoom,
    required this.width,
    required this.height,
    this.bearing = 0,
    double pitch = 0,
    this.roll = 0,
    this.fov = defaultFov,
    this.pad = EdgeInsets2.zero,
    this.globeness = 0,
    this.groundElevation = 0,
    this.groundLowest = 0,
    this.groundHighest = 0,
    this.isRaised = false,
    this.latitude,
  }) : pitch = pitch.clamp(0, maxPitch) {
    final b = bearing * math.pi / 180;
    final r = roll * math.pi / 180;
    _cosR = math.cos(r);
    _sinR = math.sin(r);
    final p = this.pitch * math.pi / 180;
    _cosB = math.cos(b);
    _sinB = math.sin(b);
    _cosP = math.cos(p);
    _sinP = math.sin(p);
    worldSize = 512 * math.pow(2, zoom).toDouble();
    cameraToCenterDistance = 0.5 / math.tan(fov / 2) * height;
    _k = _sinP / cameraToCenterDistance;
    _cx = centerX * worldSize;
    _cy = centerY * worldSize;
    // MapLibre's centre of the drawn area, `edge_insets.ts`'s `getCenter`:
    // the middle of what the padding leaves, kept inside the screen. The
    // camera looks there, so everything projects about _sx and _sy
    // instead of the screen's middle.
    _sx = ((pad.left + width - pad.right) / 2).clamp(0.0, width);
    _sy = ((pad.top + height - pad.bottom) / 2).clamp(0.0, height);
  }

  /// Whether [other] looks at the same place from the same camera.
  bool sameCamera(MapView other) =>
      centerX == other.centerX &&
      centerY == other.centerY &&
      zoom == other.zoom &&
      pitch == other.pitch &&
      bearing == other.bearing &&
      roll == other.roll &&
      fov == other.fov &&
      width == other.width &&
      height == other.height &&
      screenCenter == other.screenCenter;

  /// MapLibre GL JS's default, from `transform_helper.ts`.
  static const double defaultFov = 0.6435011087932844;

  /// MapLibre's highest pitch. Past about 60 degrees the horizon is in
  /// view: the ground ends at [horizonY] and the sky is above it.
  static const double maxPitch = 85;

  /// Where the ground ends on the screen, in logical pixels from the top:
  /// MapLibre's mercator horizon, short of the true horizon so the ground
  /// drawn has a finite far edge. Negative while it is above the screen.
  late final double horizonY =
      _sy -
      cameraToCenterDistance *
          math.min(
            math.tan((90 - pitch) * math.pi / 180) * 0.85,
            math.tan((89.25 - pitch) * math.pi / 180),
          );

  /// Where MapLibre starts the sky of the flat map: [horizonY], or where the
  /// far plane cuts the lowest ground in view, less a pixel, when that is
  /// higher on the screen.
  late final double skyY = () {
    if (_sinP <= 1e-6) return horizonY;
    final lowest = math.min(0.0, math.min(groundElevation, groundLowest));
    final height =
        cameraToCenterDistance * _cosP +
        (groundElevation - lowest) * _pixelsPerMeter;
    if (height <= 0) return horizonY;
    final above =
        cameraToCenterDistance * (_cosP - height / farDistance) / _sinP - 1;
    return math.min(horizonY, _sy - above);
  }();

  /// The centre as a fraction of the world's width and height.
  final double centerX, centerY;
  final double zoom;

  /// Degrees clockwise: 90 puts east at the top of the screen.
  final double bearing;

  /// Degrees from looking straight down.
  final double pitch;

  /// Degrees the camera turns about its line of sight, as MapLibre's
  /// `roll`: the picture turns counterclockwise about the screen's centre.
  final double roll;

  /// Vertical field of view in radians.
  final double fov;
  final double width, height;

  /// The space kept free around the drawn area, in pixels, as an app
  /// insets a map under a sheet. The camera looks at the middle of what it
  /// leaves, so the ground under those edges is off screen.
  final EdgeInsets2 pad;
  ({double x, double y}) get screenCenter => (x: _sx, y: _sy);

  /// How far from the flat map to the globe the style draws this view at:
  /// 0 is the flat map.
  final double globeness;

  /// Over raised ground, the height in metres of the ground under the
  /// centre, as MapLibre's center elevation, and the lowest height in the
  /// tile of heights there, as its `minElevationForCurrentTile`, and the
  /// highest in those between the camera and the centre. All 0 over flat
  /// ground.
  final double groundElevation, groundLowest, groundHighest;

  /// Whether hills raise the ground.
  final bool isRaised;

  /// The centre's latitude when the camera was given one: past the flat
  /// map's edge, the globe can still be centred nearer the pole.
  final double? latitude;

  /// The globe this view is drawn on, or null for the flat map.
  late final Globe? globe = globeness > 0
      ? Globe(this, transition: globeness)
      : null;

  /// The same view drawn [amount] of the way to the globe.
  MapView withGlobe(double amount) => MapView(
    centerX: centerX,
    centerY: centerY,
    zoom: zoom,
    width: width,
    height: height,
    bearing: bearing,
    pitch: pitch,
    roll: roll,
    fov: fov,
    pad: pad,
    globeness: amount,
    groundElevation: groundElevation,
    groundLowest: groundLowest,
    groundHighest: groundHighest,
    isRaised: isRaised,
    latitude: latitude,
  );

  /// The same view over raised ground, the centre [elevation] metres high
  /// the tile of heights under it reaching down to [lowest], and the ground
  /// from there to the camera up to [highest].
  MapView withGround(double elevation, double lowest, double highest) =>
      MapView(
        centerX: centerX,
        centerY: centerY,
        zoom: zoom,
        width: width,
        height: height,
        bearing: bearing,
        pitch: pitch,
        roll: roll,
        fov: fov,
        pad: pad,
        globeness: globeness,
        groundElevation: elevation,
        groundLowest: lowest,
        groundHighest: highest,
        isRaised: true,
        latitude: latitude,
      );

  late final double worldSize;
  late final double cameraToCenterDistance;
  late final double _cosB, _sinB, _cosP, _sinP, _k, _cx, _cy, _sx, _sy;
  late final double _cosR, _sinR;

  /// Where a point of the unrolled picture, in logical pixels, lands on
  /// the screen once the camera's [roll] turns it.
  ({double x, double y}) rolled(double x, double y) {
    if (roll == 0) return (x: x, y: y);
    final dx = x - _sx, dy = y - _sy;
    return (
      x: dx * _cosR + dy * _sinR + _sx,
      y: -dx * _sinR + dy * _cosR + _sy,
    );
  }

  /// The screen's bounds in the unrolled picture: the whole screen when the
  /// camera does not roll, else the box its turned corners reach.
  late final ({double left, double top, double right, double bottom})
  unrolledBounds = () {
    if (roll == 0) return (left: 0.0, top: 0.0, right: width, bottom: height);
    var l = double.infinity, t = double.infinity;
    var r = -double.infinity, b = -double.infinity;
    for (final (x, y) in [
      (0.0, 0.0),
      (width, 0.0),
      (width, height),
      (0.0, height),
    ]) {
      final dx = x - _sx, dy = y - _sy;
      final ux = dx * _cosR - dy * _sinR + _sx;
      final uy = dx * _sinR + dy * _cosR + _sy;
      l = math.min(l, ux);
      t = math.min(t, uy);
      r = math.max(r, ux);
      b = math.max(b, uy);
    }
    return (left: l, top: t, right: r, bottom: b);
  }();

  WorldPoint get center => (x: _cx, y: _cy);

  /// The same view with its [pad] replaced, for a camera that moves.
  MapView copyWithPad(EdgeInsets2 pad) => MapView(
    centerX: centerX,
    centerY: centerY,
    zoom: zoom,
    width: width,
    height: height,
    bearing: bearing,
    pitch: pitch,
    roll: roll,
    fov: fov,
    pad: pad,
    globeness: globeness,
    groundElevation: groundElevation,
    groundLowest: groundLowest,
    groundHighest: groundHighest,
    isRaised: isRaised,
    latitude: latitude,
  );

  /// Where the camera is: over world point [x], [y] at [height], all in
  /// world pixels.
  ({double x, double y, double height}) get eye {
    final back = cameraToCenterDistance * _sinP;
    return (
      x: _cx - _sinB * back,
      y: _cy + _cosB * back,
      height: cameraToCenterDistance * _cosP,
    );
  }

  /// Ground offset from the centre, turned so v points down the screen.
  (double, double) _uv(double x, double y) {
    final dx = x - _cx, dy = y - _cy;
    return (_cosB * dx + _sinB * dy, -_sinB * dx + _cosB * dy);
  }

  /// How far a ground point is from the camera relative to the centre: 1 at
  /// the centre, more behind it.
  double depth(double x, double y) =>
      1 - _k * (-_sinB * (x - _cx) + _cosB * (y - _cy));

  /// Where [projectAt] put the last point on the screen, and its [depth].
  double outX = 0, outY = 0, outDepth = 1;

  /// [projectAt] on the ground.
  void projectTo(double x, double y, [double h = 0]) => projectAt(x, y, h);

  /// [project] without making an object: the result goes to [outX],
  /// [outY] and [outDepth]. Labels project thousands of points a frame,
  /// and a record per point kept the collector busy.
  ///
  /// A point [h] world pixels above the ground comes nearer the camera and
  /// rises on the screen with it.
  void projectAt(double x, double y, double h) {
    if (globe case final globe?) {
      _projectGlobe(globe, x, y, h);
      return;
    }
    _projectFlat(x, y, h);
  }

  void _projectGlobe(Globe globe, double x, double y, double h) {
    final (gx, gy, gz) = Globe.surface(x / worldSize, y / worldSize);
    final lift = 1 + h / globe.radius;
    globe.projectSphere(gx * lift, gy * lift, gz * lift);
    final amount = globe.transition;
    var sx = globe.outX, sy = globe.outY;
    var depth = globe.outW / cameraToCenterDistance;
    // Mixed before the division by depth, as the shaders mix the two: mixed
    // after it, a place behind the flat map's camera landed on the screen.
    if (amount < 1) {
      _projectFlat(x, y, h, rolls: false);
      final flat = outDepth * (1 - amount), round = depth * amount;
      depth = flat + round;
      sx = (outX * flat + sx * round) / depth;
      sy = (outY * flat + sy * round) / depth;
    }
    if (!globe.outFaces) sx = sy = -1e6;
    if (roll != 0 && sx > -1e5) {
      final dx = sx - _sx, dy = sy - _sy;
      sx = dx * _cosR + dy * _sinR + _sx;
      sy = -dx * _sinR + dy * _cosR + _sy;
    }
    outX = sx;
    outY = sy;
    outDepth = depth;
  }

  /// The flat map's projection of the ground as twelve numbers a shader
  /// applies to a point given from the centre in fractions of the world:
  /// the world's width and the tilt's pull, the bearing's cosine and sine
  /// and the pitch's cosine, then the roll's cosine and sine and the
  /// screen point the camera looks at. What [projectAt] does at no height.
  void flatProjection(Float32List out) {
    out
      ..[0] = 0
      ..[1] = 0
      ..[2] = worldSize
      ..[3] = _k
      ..[4] = _cosB
      ..[5] = _sinB
      ..[6] = _cosP
      ..[7] = 0
      ..[8] = _cosR
      ..[9] = _sinR
      ..[10] = _sx
      ..[11] = _sy;
  }

  void _projectFlat(double x, double y, double h, {bool rolls = true}) {
    final dx = x - _cx, dy = y - _cy;
    final u = _cosB * dx + _sinB * dy;
    final v = -_sinB * dx + _cosB * dy;
    final w = 1 - _k * v - h * _cosP / cameraToCenterDistance;
    final ox = u / w, oy = (_cosP * v - _sinP * h) / w;
    outDepth = w;
    if (!rolls) {
      outX = ox + _sx;
      outY = oy + _sy;
      return;
    }
    outX = ox * _cosR + oy * _sinR + _sx;
    outY = -ox * _sinR + oy * _cosR + _sy;
  }

  /// Where a ground point lands on the screen, in logical pixels.
  ({double x, double y}) project(double x, double y) {
    final (u, v) = _uv(x, y);
    final w = 1 - _k * v;
    final ox = u / w, oy = _cosP * v / w;
    return (
      x: ox * _cosR + oy * _sinR + _sx,
      y: -ox * _sinR + oy * _cosR + _sy,
    );
  }

  /// Where the camera stands on the ground, in world pixels.
  WorldPoint get cameraGround {
    final v = cameraToCenterDistance * _sinP;
    return (x: _cx - _sinB * v, y: _cy + _cosB * v);
  }

  /// [depth] for a point [z] world pixels above the ground: at or below
  /// zero the point is behind the camera.
  double depth3(double x, double y, double z) =>
      1 - _k * _uv(x, y).$2 - z * _cosP / cameraToCenterDistance;

  /// Where the point [x], [y] world pixels, [z] world pixels above the
  /// ground, lands on the screen.
  ({double x, double y}) project3(double x, double y, double z) {
    final (u, v) = _uv(x, y);
    final w = 1 - _k * v - z * _cosP / cameraToCenterDistance;
    final ox = u / w, oy = (_cosP * v - _sinP * z) / w;
    return (
      x: ox * _cosR + oy * _sinR + _sx,
      y: -ox * _sinR + oy * _cosR + _sy,
    );
  }

  /// MapLibre's scale for labels at a ground point
  /// (`projection.ts`, `getPerspectiveRatio`).
  double perspectiveRatio(double x, double y) => 0.5 + 0.5 / depth(x, y);

  /// The ground point under a screen point, or null above the horizon.
  WorldPoint? unproject(double sx, double sy) {
    final dx = sx - _sx, dy = sy - _sy;
    return _unprojectUnrolled(dx * _cosR - dy * _sinR, dx * _sinR + dy * _cosR);
  }

  /// The point [t] of the way along the line of sight through a screen
  /// point: 0 is the camera, 1 as far as the point the camera looks at.
  /// It is in world pixels, its height above the ground at the centre.
  ({double x, double y, double height}) alongSight(
    double sx,
    double sy,
    double t,
  ) {
    final dx = sx - _sx, dy = sy - _sy;
    final rx = dx * _cosR - dy * _sinR, ry = dx * _sinR + dy * _cosR;
    if (globe case final globe?) return _overGlobe(globe, rx, ry, t);
    final eyeV = cameraToCenterDistance * _sinP;
    final eyeH = cameraToCenterDistance * _cosP;
    final u = rx * t;
    final v = eyeV + (ry * _cosP - eyeV) * t;
    return (
      x: _cx + _cosB * u - _sinB * v,
      y: _cy + _sinB * u + _cosB * v,
      height: eyeH + (-ry * _sinP - eyeH) * t,
    );
  }

  /// [alongSight] on [globe]. Part of the way to the flat map each place is
  /// that far between where the two put it as the camera sees them, so the
  /// place is found by correcting a first guess by what it misses.
  ({double x, double y, double height}) _overGlobe(
    Globe globe,
    double rx,
    double ry,
    double t,
  ) {
    final (px, py, pz) = globe.alongSight(rx, ry, t);
    final far = math.sqrt(px * px + py * py + pz * pz);
    final under = Globe.toWorld(px / far, py / far, pz / far);
    final aside = under.x - centerX;
    var x = (centerX + aside - aside.roundToDouble()) * worldSize;
    var y = under.y * worldSize, height = (far - 1) * globe.radius;
    final amount = globe.transition;
    if (amount >= 1) return (x: x, y: y, height: height);
    final (east, north, up) = globe.fromMiddle(px, py, pz);
    for (var i = 0; i < 6; i++) {
      final (gx, gy, gz) = Globe.surface(x / worldSize, y / worldSize);
      final lift = 1 + height / globe.radius;
      final (e, n, u) = globe.fromMiddle(gx * lift, gy * lift, gz * lift);
      final offX = east - (x - _cx) * (1 - amount) - e * amount;
      final offY = north - (_cy - y) * (1 - amount) - n * amount;
      final offUp = up - height * (1 - amount) - u * amount;
      x += offX;
      y -= offY;
      height += offUp;
      if (offX.abs() + offY.abs() + offUp.abs() < 1e-3) break;
    }
    return (x: x, y: y, height: height);
  }

  /// How many pixels of ground a drag moves for one pixel of the finger, at
  /// most: nearer the horizon a pixel is worth more than anyone can steer.
  static const _mostGrip = 30.0;

  /// The point under screen point [sx], [sy] on a plane [height] world
  /// pixels above the ground at the centre, for a drag that holds it. Close
  /// to the horizon and above it, where there is no such point, it goes on
  /// from the last one at an even pace.
  WorldPoint grip(double sx, double sy, double height) {
    final dx = sx - _sx, dy = sy - _sy;
    final rx = dx * _cosR - dy * _sinR, ry = dx * _sinR + dy * _cosR;
    final d = cameraToCenterDistance;
    final eyeV = d * _sinP, eyeH = d * _cosP;
    final above = eyeH - math.min(height, eyeH * 0.8);
    final nearest = math.sqrt(above * d / _mostGrip);
    final sinks = eyeH + ry * _sinP;
    final held = math.max(sinks, nearest);
    final heldY = _sinP == 0 ? ry : (held - eyeH) / _sinP;
    final t = above / held;
    final u = rx * t;
    final v =
        eyeV +
        (heldY * _cosP - eyeV) * t +
        (ry - heldY) * above * d / (held * held);
    return (x: _cx + _cosB * u - _sinB * v, y: _cy + _sinB * u + _cosB * v);
  }

  /// [unproject] for an offset from the screen's centre in the unrolled
  /// picture.
  WorldPoint? _unprojectUnrolled(double rx, double ry) {
    final denominator = _cosP + ry * _k;
    if (denominator <= 1e-9) return null;
    final v = ry / denominator;
    final u = rx * (1 - _k * v);
    return (x: _cx + _cosB * u - _sinB * v, y: _cy + _sinB * u + _cosB * v);
  }

  /// A column-major matrix for `Canvas.transform` that moves what [from]
  /// showed on its screen to where this view shows the same ground: a
  /// picture of the map taken with one camera, shown for another. Exact
  /// for whatever lies on the ground. Null where the ground cannot be
  /// matched: on the globe, or where a point of [from]'s screen it is
  /// matched by lies above its horizon or behind this camera.
  Float64List? warpFrom(MapView from) {
    if (globe != null || from.globe != null) return null;
    final w = from.width, h = from.height;
    final source = [(0.0, h), (w, h), (w, h * 0.55), (0.0, h * 0.55)];
    final rows = List.generate(8, (_) => Float64List(9));
    for (final (i, (x, y)) in source.indexed) {
      final ground = from.unproject(x, y);
      if (ground == null) return null;
      final gx = ground.x / from.worldSize * worldSize;
      final gy = ground.y / from.worldSize * worldSize;
      if (depth(gx, gy) <= 1e-6) return null;
      final (x: u, y: v) = project(gx, gy);
      rows[i * 2].setAll(0, [x, y, 1, 0, 0, 0, -u * x, -u * y, u]);
      rows[i * 2 + 1].setAll(0, [0, 0, 0, x, y, 1, -v * x, -v * y, v]);
    }
    final hm = _solve(rows);
    if (hm == null) return null;
    return Float64List.fromList([
      hm[0], hm[3], 0, hm[6], //
      hm[1], hm[4], 0, hm[7],
      0, 0, 1, 0,
      hm[2], hm[5], 0, 1,
    ]);
  }

  /// The solution of the linear system [rows], each its coefficients and
  /// then its right-hand side, or null when it has none.
  static List<double>? _solve(List<Float64List> rows) {
    final n = rows.length;
    for (var c = 0; c < n; c++) {
      var pivot = c;
      for (var r = c + 1; r < n; r++) {
        if (rows[r][c].abs() > rows[pivot][c].abs()) pivot = r;
      }
      if (rows[pivot][c].abs() < 1e-12) return null;
      final swap = rows[c];
      rows[c] = rows[pivot];
      rows[pivot] = swap;
      for (var r = 0; r < n; r++) {
        if (r == c) continue;
        final k = rows[r][c] / rows[c][c];
        if (k == 0) continue;
        for (var j = c; j <= n; j++) {
          rows[r][j] -= k * rows[c][j];
        }
      }
    }
    return [for (var r = 0; r < n; r++) rows[r][n] / rows[r][r]];
  }

  /// A column-major matrix for `Canvas.transform` that draws world pixels,
  /// less [originX] and [originY], where they appear on the screen. Keeping
  /// the origin near the view keeps the numbers small enough for the GPU's
  /// single precision.
  Float64List matrix({double originX = 0, double originY = 0}) {
    final hw = _sx, hh = _sy;
    final m = _cosP - hh * _k;
    final v0 = _sinB * _cx - _cosB * _cy;
    final u0 = -(_cosB * _cx + _sinB * _cy);
    final a = _cosB + hw * _k * _sinB, b = _sinB - hw * _k * _cosB;
    final c = -m * _sinB, d = m * _cosB;
    final e = _k * _sinB, f = -_k * _cosB;
    final tx = u0 - hw * _k * v0 + hw;
    final ty = m * v0 + hh;
    final tw = 1 - _k * v0;
    final m4 = Float64List.fromList([
      a, c, 0, e, //
      b, d, 0, f, //
      0, 0, 1, 0, //
      tx + a * originX + b * originY,
      ty + c * originX + d * originY,
      0,
      tw + e * originX + f * originY,
    ]);
    if (roll != 0) {
      for (var col = 0; col < 16; col += 4) {
        final x = m4[col] - _sx * m4[col + 3];
        final y = m4[col + 1] - _sy * m4[col + 3];
        m4[col] = x * _cosR + y * _sinR + _sx * m4[col + 3];
        m4[col + 1] = -x * _sinR + y * _cosR + _sy * m4[col + 3];
      }
    }
    return m4;
  }

  /// A column-major matrix from world pixels less [originX], [originY], with
  /// z the height above the ground in world pixels, to clip space: x and y
  /// as the screen shows them, y up, and depth from 0 at [near] to 1 at
  /// [far], both as multiples of the camera's distance to the centre.
  /// [near] defaults to MapLibre's, a fiftieth of the screen's height.
  Float64List clipMatrix({
    double originX = 0,
    double originY = 0,
    double? near,
    double far = 20,
  }) {
    near ??= height / 50 / cameraToCenterDistance;
    final u0 = -(_cosB * _cx + _sinB * _cy) + _cosB * originX + _sinB * originY;
    final v0 = _sinB * _cx - _cosB * _cy - _sinB * originX + _cosB * originY;
    final w = width, h = height, d = cameraToCenterDistance;
    final a = far / (far - near), b = near * far / (near - far);
    final wx = _k * _sinB, wy = -_k * _cosB, wz = -_cosP / d, wc = 1 - _k * v0;
    // The camera looks at the middle of what the padding leaves, so the map
    // is drawn as though that were the screen's middle: clip x and y are
    // shifted by the offset from the screen's middle, a fraction of the
    // screen each way (MapLibre's off-centre perspective, `m[8]` `m[9]`).
    final ox = (_sx - width / 2) * 2 / w;
    // Clip y runs up the screen, so the offset from the screen's middle
    // points the other way from the screen's.
    final oy = (height / 2 - _sy) * 2 / h;
    final m4 = Float64List.fromList([
      2 * _cosB / w, 2 * _cosP * _sinB / h, a * wx, wx, //
      2 * _sinB / w, -2 * _cosP * _cosB / h, a * wy, wy,
      0, 2 * _sinP / h, a * wz, wz,
      2 * u0 / w + ox * wc, -2 * _cosP * v0 / h + oy * wc, a * wc + b, wc,
    ]);
    if (roll != 0) {
      // Clip x and y back to pixels from the screen's centre, y down,
      // turned there, and back to clip space.
      final kx = w / 2 - _sx, ky = h / 2 - _sy;
      for (var col = 0; col < 16; col += 4) {
        final cw = m4[col + 3];
        final px = m4[col] * w / 2 + cw * kx;
        final py = -m4[col + 1] * h / 2 + cw * ky;
        final rx = px * _cosR + py * _sinR;
        final ry = -px * _sinR + py * _cosR;
        m4[col] = (rx - cw * kx) * 2 / w;
        m4[col + 1] = -(ry - cw * ky) * 2 / h;
      }
    }
    return m4;
  }

  late final double _pixelsPerMeter =
      worldSize /
      (_earthCircumference *
          math.cos(math.atan(_sinh(math.pi * (1 - 2 * centerY)))));

  /// How far the camera is from sea level along its line of sight, in world
  /// pixels, as MapLibre's `cameraToSeaLevelDistance`: the near plane of its
  /// terrain fog.
  late final double seaLevelDistance = math.max(
    cameraToCenterDistance / 2,
    cameraToCenterDistance +
        groundElevation *
            _pixelsPerMeter /
            math.cos(math.min(pitch, 89.25) * math.pi / 180),
  );

  /// How far MapLibre's far plane lies along the camera's line of sight,
  /// in world pixels (`_calculateNearFarZ`): far enough for the ground up to
  /// the horizon, measured from a plane under the lowest of the centre's
  /// ground, the tile of heights under it and 100 metres under the camera,
  /// so a low camera sees the ground run on past the horizon.
  late final double farDistance = () {
    final p = math.min(pitch, 89.25) * math.pi / 180;
    final d = cameraToCenterDistance;
    final offsetY = _sy - height / 2;
    final pixelsPerMeter = _pixelsPerMeter;
    final altitude =
        math.cos(pitch * math.pi / 180) * d / pixelsPerMeter + groundElevation;
    final lowestElevation = math.min(
      math.min(groundElevation, groundLowest),
      altitude - 100,
    );
    final lowest = lowestElevation < 0
        ? seaLevelDistance - lowestElevation * pixelsPerMeter / math.cos(p)
        : seaLevelDistance;
    final ground = math.pi / 2 + pitch * math.pi / 180;
    double reach(double angle) =>
        math.sin(angle) *
        lowest /
        math.sin((math.pi - ground - angle).clamp(0.01, math.pi - 0.01));
    final r = roll * math.pi / 180;
    final zfov =
        fov * (math.cos(r).abs() * height + math.sin(r).abs() * width) / height;
    final above = math.min(zfov * (0.5 + offsetY / height), math.pi / 2);
    final horizon = _sy - horizonY;
    final horizonAngle = math.atan(horizon / d);
    const least = (90 - 89.25) * math.pi / 180;
    final toHorizon = horizonAngle > least
        ? 2 * horizonAngle * (0.5 + offsetY / (horizon * 2))
        : least;
    return (math.sin(p) * math.min(reach(above), reach(toHorizon)) + lowest) *
        1.01;
  }();

  /// MapLibre's `earthRadius` times two pi, in metres.
  static const double _earthCircumference = 2 * math.pi * 6371008.8;

  static double _sinh(double x) => (math.exp(x) - math.exp(-x)) / 2;

  /// Where the far plane cuts the ground on the screen, in logical pixels
  /// from the top; negative while that is above the screen.
  late final double groundTopY = pitch == 0
      ? -double.infinity
      : _sy +
            cameraToCenterDistance *
                _cosP /
                _sinP *
                (cameraToCenterDistance / farDistance - 1);

  /// The ground the screen shows, as the corners of a convex polygon in
  /// world pixels: four, clockwise from the top left, its far edge at
  /// [groundTopY] when that is on the screen, over flat ground. With [beyond], over raised ground, the far edge may
  /// lie up to that many pixels above the screen's top instead: hills
  /// there rise into view, as far off as MapLibre's far plane lets them.
  /// With [standing], the ground under anything up to that many metres
  /// tall that the screen shows, though the ground itself is off it.
  List<WorldPoint> ground({double beyond = 0, double standing = 0}) {
    final far = math.max(beyond > 0 ? -beyond : unrolledBounds.top, groundTopY);
    final (:left, :right, :bottom, top: _) = unrolledBounds;
    final corners = [
      _unprojectUnrolled(left - _sx, far - _sy)!,
      _unprojectUnrolled(right - _sx, far - _sy)!,
      _unprojectUnrolled(right - _sx, bottom - _sy)!,
      _unprojectUnrolled(left - _sx, bottom - _sy)!,
    ];
    final (x: ex, y: ey, height: eh) = eye;
    final more = <WorldPoint>[];
    final below = (groundElevation - groundLowest) * _pixelsPerMeter;
    if (beyond > 0 && below > 0) {
      // Ground lower than the centre shows from farther out: the ground is
      // also met where each corner's line of sight reaches the lowest
      // ground near the centre, though no farther than the far plane, as
      // MapLibre culls tiles by their lowest height.
      final reach = (eh + below) / eh;
      for (final c in corners) {
        final dx = c.x - ex, dy = c.y - ey;
        final flat = math.sqrt(dx * dx + dy * dy);
        final most = math.max(flat, farDistance);
        final k = flat * reach > most ? most / flat : reach;
        more.add((x: ex + dx * k, y: ey + dy * k));
      }
    }
    final above =
        math.max(standing, groundHighest - groundElevation) * _pixelsPerMeter;
    if (above > 0) {
      // A building, or a slope beside the camera, stands into view from
      // ground below the screen's bottom where each corner's line of sight
      // passes its top.
      final k = math.max(0.0, (eh - above) / eh);
      for (final c in corners) {
        more.add((x: ex + (c.x - ex) * k, y: ey + (c.y - ey) * k));
      }
    }
    return more.isEmpty ? corners : _hull([...corners, ...more]);
  }

  /// How tall, in metres, the buildings a tile is kept for may stand: none
  /// until the screen's bottom edge looks within 15 degrees of the horizon,
  /// then up to [tallest] as it nears it, as MapLibre's
  /// `getElevationForTileCulling`.
  double standingFor({double tallest = 500}) {
    final bottomAboveHorizon = 89.25 - pitch - fov * 90 / math.pi;
    return ((15 - bottomAboveHorizon) / 15).clamp(0.0, 1.0) * tallest;
  }

  /// The convex hull of [points], clockwise as the screen shows it.
  static List<WorldPoint> _hull(List<WorldPoint> points) {
    final sorted = [...points]
      ..sort((a, b) => a.x != b.x ? a.x.compareTo(b.x) : a.y.compareTo(b.y));
    double cross(WorldPoint o, WorldPoint a, WorldPoint b) =>
        (a.x - o.x) * (b.y - o.y) - (a.y - o.y) * (b.x - o.x);
    final lower = <WorldPoint>[], upper = <WorldPoint>[];
    for (final p in sorted) {
      while (lower.length >= 2 &&
          cross(lower[lower.length - 2], lower.last, p) <= 0) {
        lower.removeLast();
      }
      lower.add(p);
    }
    for (final p in sorted.reversed) {
      while (upper.length >= 2 &&
          cross(upper[upper.length - 2], upper.last, p) <= 0) {
        upper.removeLast();
      }
      upper.add(p);
    }
    return [
      ...lower.sublist(0, lower.length - 1),
      ...upper.sublist(0, upper.length - 1),
    ];
  }

  /// The tiles that cover the ground in view. As MapLibre covers a map,
  /// every tile is at the view's zoom unless [variableZoom], which MapLibre
  /// allows with terrain, or the view is pitched past 60 degrees: then each
  /// tile is at the zoom its distance from the camera asks for, by MapLibre's
  /// `calculateTileZoom`. Tiles off the [ground] reaching [beyond] the
  /// screen's top are left out, and with [standing], tiles whose buildings
  /// up to that many metres tall reach into view are kept. Each copy of the
  /// world in view has its own
  /// columns, counted on past the world's edge, not wrapped.
  List<CoverTile> cover({
    required int maxZoom,
    int minZoom = 0,
    double hold = 0,
    bool variableZoom = false,
    double beyond = 0,
    double standing = 0,
  }) {
    if (globe case final globe?) {
      return globe.cover(maxZoom: maxZoom, minZoom: minZoom, hold: hold);
    }
    final camH = eye.height;
    final tileZoom = variableZoom || pitch > 60 ? _TileZoom(this) : null;
    return _tilesOver(
      ground(beyond: beyond, standing: standing),
      tileZoom == null
          ? _OneZoom(
              (zoom + hold).floor(),
              math.min((zoom + hold).floor(), maxZoom),
            )
          : _ZoomByDistance(tileZoom, zoom + hold, camH, maxZoom, minZoom),
    );
  }

  static const _copies = 4;

  /// The tiles over [quad], nearest the camera first, taken from the whole
  /// world down as [rule] says.
  List<CoverTile> _tilesOver(List<WorldPoint> quad, _CoverRule rule) {
    final walk = _CoverWalk(this, _Hull(quad), rule);
    // A tilted view's ground can reach far past the horizon; a few copies
    // of the world each side of the centre's are as far as tiles are drawn.
    var west = double.infinity, east = double.negativeInfinity;
    for (final p in quad) {
      west = math.min(west, p.x / worldSize);
      east = math.max(east, p.x / worldSize);
    }
    final first = math.max(west.floor(), -_copies);
    final last = math.min(east.floor(), _copies);
    for (var copy = first; copy <= last; copy++) {
      walk.visit(0, copy, 0);
    }
    return walk.out..sort(_nearestFirst);
  }

  static int _nearestFirst(CoverTile a, CoverTile b) => a.distance < b.distance
      ? -1
      : a.distance > b.distance
      ? 1
      : 0;

  /// How far from the camera buildings stand in this view, when its cover
  /// gives far tiles coarser zooms; null where every tile is at the view's
  /// zoom, and on the globe.
  ///
  /// MapLibre's tile zoom follows how small the ground is drawn, and a
  /// tilted view draws far ground thin; a building stands across the line
  /// of sight and keeps its size, so its tiles are wanted much farther out
  /// than the ground's.
  BuildingReach? buildingReach({bool variableZoom = false}) {
    if (globe != null || !(variableZoom || pitch > 60)) return null;
    return BuildingReach._(cameraToCenterDistance * 3.4);
  }

  /// The tiles of zoom [z] in view with ground within [reach] world pixels
  /// of the camera, nearest first: where buildings stand, whatever zoom
  /// [cover] gives the ground under them.
  List<CoverTile> coverWithin(int z, double reach, {double standing = 0}) {
    if (globe != null) return const [];
    return _tilesOver(ground(standing: standing), _WithinReach(z, reach));
  }
}

/// What to do with a tile a cover comes to: the zoom to take it laid out
/// for, or [descend] to its four children, or [leaveOut] it and all under
/// it. The tile is at zoom `z`, its nearest ground `flat` world pixels from
/// the point under the camera and `distance` from the camera.
abstract class _CoverRule {
  static const descend = -1, leaveOut = -2;

  int over(int z, double flat, double distance);
}

/// Every tile at the view's zoom, [_asked], as far as there are any.
class _OneZoom implements _CoverRule {
  _OneZoom(this._asked, this._top);

  final int _asked, _top;

  @override
  int over(int z, double flat, double distance) =>
      z >= _top ? math.max(z, _asked) : _CoverRule.descend;
}

/// Each tile at the zoom its distance asks for. Those nearer the camera
/// than the centre ask for deeper zooms than the view's own, as deep as
/// [_deepest].
class _ZoomByDistance implements _CoverRule {
  _ZoomByDistance(
    this._tileZoom,
    this._zoom,
    this._height,
    this._deepest,
    this._least,
  );

  final _TileZoom _tileZoom;
  final double _zoom, _height;
  final int _deepest, _least;

  @override
  int over(int z, double flat, double distance) {
    final asked = _tileZoom.at(_zoom, flat, _height).floor();
    return z >= _deepest || (z >= _least && z >= asked)
        ? math.max(z, asked)
        : _CoverRule.descend;
  }
}

/// The tiles of zoom [_at] no farther than [_reach].
class _WithinReach implements _CoverRule {
  _WithinReach(this._at, this._reach);

  final int _at;
  final double _reach;

  @override
  int over(int z, double flat, double distance) => distance > _reach
      ? _CoverRule.leaveOut
      : z >= _at
      ? z
      : _CoverRule.descend;
}

/// Collects the tiles of a cover.
class _CoverWalk {
  _CoverWalk(MapView view, this._hull, this._rule)
    : _worldSize = view.worldSize,
      _camX = view._cx - view._sinB * view.cameraToCenterDistance * view._sinP,
      _camY = view._cy + view._cosB * view.cameraToCenterDistance * view._sinP,
      _camH = view.cameraToCenterDistance * view._cosP;

  final double _worldSize, _camX, _camY, _camH;
  final _Hull _hull;
  final _CoverRule _rule;
  final List<CoverTile> out = [];

  void visit(int z, int x, int y) {
    final span = _worldSize / (1 << z);
    final left = x * span, upper = y * span;
    final right = left + span, lower = upper + span;
    if (!_hull.meets(left, upper, right, lower)) return;
    final ddx = _camX < left
        ? left - _camX
        : _camX > right
        ? right - _camX
        : 0.0;
    final ddy = _camY < upper
        ? upper - _camY
        : _camY > lower
        ? lower - _camY
        : 0.0;
    final flat = math.sqrt(ddx * ddx + ddy * ddy);
    final distance = math.sqrt(flat * flat + _camH * _camH);
    final over = _rule.over(z, flat, distance);
    if (over == _CoverRule.leaveOut) return;
    if (over != _CoverRule.descend) {
      out.add((z: z, x: x, y: y, distance: distance, over: over));
      return;
    }
    visit(z + 1, x * 2, y * 2);
    visit(z + 1, x * 2 + 1, y * 2);
    visit(z + 1, x * 2, y * 2 + 1);
    visit(z + 1, x * 2 + 1, y * 2 + 1);
  }
}

/// How far from the camera a view's buildings stand, whatever the zoom of
/// the tiles that carry them: past the far edge of a view tilted to 60
/// degrees, which stands whole. Every building sinks over the same last
/// stretch of it, so none stands past where the others have gone, and the
/// edge holds still as the view crosses a whole zoom.
final class BuildingReach {
  const BuildingReach._(this.distance);

  /// The distance, in world pixels.
  final double distance;
}

/// MapLibre's `createCalculateTileZoomFunction` with its defaults, 9.314
/// zoom levels on screen at most and a tile count ratio of 3, for one
/// view: the zoom a tile asks for at a distance from the camera.
class _TileZoom {
  _TileZoom(MapView view)
    : _fov = view.fov,
      _centre = view.cameraToCenterDistance,
      _behaviour = _behaviourFor(view.fov) {
    final half = _fov / 2;
    final pitch0 = 2 * _integral(_behaviour - 1, 0, half);
    final centrePitch = view.pitch * math.pi / 180;
    final highest = math.min(_horizon, centrePitch + half);
    final lowest = math.min(highest, centrePitch - half);
    final count = _integral(_behaviour - 1, lowest, highest);
    _crowding = _log2(math.max(1, count / pitch0 / 3)) / 2;
  }

  static const _horizon = 89.25 * math.pi / 180;

  final double _fov, _centre, _behaviour;
  late final double _crowding;

  static double _behaviourFor(double fov) =>
      2 *
      ((9.314 - 1) / _log2(math.cos(_horizon - fov) / math.cos(_horizon)) - 1);

  static double _log2(double v) => math.log(v) / math.ln2;

  /// The integral of cos(x) to the [p] from [x1] to [x2], by midpoints.
  static double _integral(double p, double x1, double x2) {
    const n = 10;
    final dx = (x2 - x1) / n;
    var sum = 0.0;
    for (var i = 0; i < n; i++) {
      sum += dx * math.pow(math.cos(x1 + (i + 0.5) * dx), p);
    }
    return sum;
  }

  /// The zoom a tile [flat] world pixels across the ground from the point
  /// under a camera [height] above it asks for, the view's centre being at
  /// [zoom].
  double at(double zoom, double flat, double height) {
    final distance = math.sqrt(flat * flat + height * height);
    final tilePitch = math.atan(flat / height);
    return zoom +
        _log2(_centre / distance / math.max(0.5, math.cos(_fov / 2))) +
        _behaviour * _log2(math.cos(tilePitch)) / 2 -
        _crowding;
  }
}

/// A convex polygon tested against many axis-aligned boxes: its bounds and
/// the side of each edge it lies on are worked out once.
class _Hull {
  _Hull(List<WorldPoint> points) : _edges = Float64List(points.length * 5) {
    final n = points.length;
    for (final p in points) {
      _minX = math.min(_minX, p.x);
      _maxX = math.max(_maxX, p.x);
      _minY = math.min(_minY, p.y);
      _maxY = math.max(_maxY, p.y);
    }
    for (var i = 0; i < n; i++) {
      final a = points[i], b = points[(i + 1) % n];
      final nx = b.y - a.y, ny = a.x - b.x;
      var side = 0.0;
      for (final p in points) {
        final d = (p.x - a.x) * nx + (p.y - a.y) * ny;
        if (d.abs() > side.abs()) side = d;
      }
      _edges
        ..[i * 5] = a.x
        ..[i * 5 + 1] = a.y
        ..[i * 5 + 2] = nx
        ..[i * 5 + 3] = ny
        ..[i * 5 + 4] = side;
    }
  }

  /// Each edge's start, its normal and how far to that normal's side the
  /// polygon reaches.
  final Float64List _edges;
  var _minX = double.infinity, _maxX = -double.infinity;
  var _minY = double.infinity, _maxY = -double.infinity;

  /// Whether the box overlaps the polygon: no edge has the whole box on
  /// the side the polygon is not on.
  bool meets(double left, double top, double right, double bottom) {
    if (_maxX < left || _minX > right || _maxY < top || _minY > bottom) {
      return false;
    }
    final edges = _edges;
    for (var e = 0; e < edges.length; e += 5) {
      final ax = edges[e], ay = edges[e + 1];
      final nx = edges[e + 2], ny = edges[e + 3], side = edges[e + 4];
      if (((left - ax) * nx + (top - ay) * ny) * side < 0 &&
          ((right - ax) * nx + (top - ay) * ny) * side < 0 &&
          ((right - ax) * nx + (bottom - ay) * ny) * side < 0 &&
          ((left - ax) * nx + (bottom - ay) * ny) * side < 0) {
        return false;
      }
    }
    return true;
  }
}
