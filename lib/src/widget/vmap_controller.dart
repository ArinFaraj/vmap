import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/scheduler.dart';
import 'package:latlong2/latlong.dart';

import '../engine.dart';
import 'motion_ticker.dart';
import '../camera/bounds.dart';
import '../camera/globe.dart';
import '../camera/grip.dart';
import '../camera/ground.dart';
import '../camera/limits.dart';
import '../gestures/exact_curve.dart';
import '../gestures/gesture_target.dart';
import '../camera/map_camera.dart';
import '../camera/mercator.dart';
import '../options.dart';
import '../tiles/query.dart';
import '../camera/view.dart';

part 'follow.dart';

/// How fast the camera moves, per second: the centre in fractions of the
/// world, zoom levels, and degrees of bearing and pitch.
typedef _Velocity = ({
  double x,
  double y,
  double zoom,
  double bearing,
  double pitch,
});

const _Velocity _still = (x: 0, y: 0, zoom: 0, bearing: 0, pitch: 0);

bool _isStill(_Velocity v) =>
    v.x == 0 && v.y == 0 && v.zoom == 0 && v.bearing == 0 && v.pitch == 0;

double _turn(double from, double to) {
  final d = (to - from) % 360;
  return d > 180 ? d - 360 : d;
}

/// What moves a camera.
enum VmapMoveReason {
  /// The user: a touch, the mouse, a key, or the glide after a release.
  gesture,

  /// The app, through a [VmapController].
  code,
}

/// Moves a [Vmap] and reads where it looks. Give one to a [Vmap] to move
/// it from code; a map without one makes its own.
class VmapController extends ChangeNotifier {
  /// A controller starting at [camera], or where the map it is given to
  /// opens.
  VmapController([VmapCamera? camera])
    : _camera = camera ?? const VmapCamera(center: LatLng(0, 0), zoom: 1),
      _unplaced = camera == null;

  VmapCamera _camera;

  /// Whether nothing has said yet where the camera is.
  bool _unplaced;
  _Motion? _motion;

  /// Where the animation under way left the camera on its last frame, and
  /// where its own path had the camera then. Something else that moves the
  /// camera meanwhile, a wheel zooming during a glide, is kept: the
  /// animation then adds only its own change of the frame.
  VmapCamera? _motionLeft, _motionWas;
  bool _motionMoved = false;
  VmapMoveReason _motionReason = VmapMoveReason.code;
  MotionTicker? _ticker;
  Size _size = Size.zero;
  bool _flat = true;
  VmapLimits _limits = const VmapLimits();
  bool _animates = true;

  /// The area to open on, until a map has laid this controller out.
  ({VmapBounds bounds, EdgeInsets padding, double? maxZoom})? _opening;
  final _clock = Stopwatch()..start();
  final _samples = <(int, VmapCamera)>[];
  VmapEngine? _engine;
  int _followers = 0;

  /// Where the map looks.
  VmapCamera get camera => _camera;

  /// Jumps to [to] at once, stopping any animation. A wheel the user turns
  /// goes on zooming only where [to] is a step away at the zoom the camera
  /// has, as when an app follows a place frame by frame.
  set camera(VmapCamera to) {
    if (!_keepsFollowing(to)) _unfollow();
    _halt();
    final takesOver = to.zoom != _camera.zoom || _isJump(_camera, to);
    final interrupts = takesOver && (_stopZoom() || _holds);
    if (takesOver) _letGo();
    _set(to, VmapMoveReason.code);
    if (interrupts) notifyListeners();
  }

  /// Ends the zoom of a mouse wheel, which has frames of its own. Returns
  /// whether one was under way.
  bool Function() _stopZoom = _noZoom;

  static bool _noZoom() => false;

  /// What moved the camera last, so an app that follows something can stop
  /// once the user takes the map: read it in `Vmap.onCameraMove`, or hear of
  /// each change through `Vmap.onCameraMoveStarted`.
  VmapMoveReason get moveReason => _reason;
  VmapMoveReason _reason = VmapMoveReason.code;
  bool _placed = false;

  /// What draws the map this controller moves, once the map is built.
  VmapEngine? get engine => _engine;

  /// Whether an animation is moving the camera.
  bool get isMoving => _motion != null;

  /// Where the running camera animation ends, while one runs, or where
  /// [headFor] said the camera is going.
  VmapCamera? get destination => _motion?.at(1) ?? _heading;

  VmapCamera? _heading;

  /// Tells the map where code that moves [camera] itself, frame by frame,
  /// is taking it, so the tiles there load on the way as they do for
  /// [flyTo]. Null once it has arrived.
  void headFor(VmapCamera? camera) => _heading = camera;

  /// How fast the camera has moved over the last few frames, or still when
  /// it last moved more than a moment ago.
  _Velocity get _velocity {
    if (_samples.length < 2) return _still;
    final now = _clock.elapsedMicroseconds;
    final (t1, last) = _samples.last;
    if (now - t1 > 50000) return _still;
    final (t0, first) = _samples.first;
    final dt = (t1 - t0) / 1e6;
    if (dt < 0.008) return _still;
    return (
      x: eastward(first.worldX, last.worldX) / dt,
      y: (last.worldY - first.worldY) / dt,
      zoom: (last.zoom - first.zoom) / dt,
      bearing: _turn(first.bearing, last.bearing) / dt,
      pitch: (last.pitch - first.pitch) / dt,
    );
  }

  MapView get _view => _camera.view(_size.width, _size.height);

  GroundView get _ground => _see(_camera);

  GroundView _see(VmapCamera camera) =>
      _engine?.groundOf(camera, _size) ??
      GroundView(camera.view(_size.width, _size.height));

  late final CameraGrip _grip = CameraGrip(_see);

  /// Whether the user moves the map over ground that is held meanwhile.
  bool _holds = false;

  void _hold() {
    if (_holds) return;
    _holds = true;
    _engine?.holdsGround = true;
  }

  /// Lets go of the ground, and has [camera] name the place and the zoom it
  /// now looks at. The picture stays as it is.
  void _letGo() {
    if (!_holds) return;
    _holds = false;
    _camera = _grounded();
    _engine?.holdsGround = false;
  }

  bool _settle() {
    final before = _camera;
    _letGo();
    if (_camera == before) return false;
    notifyListeners();
    return true;
  }

  VmapCamera _grounded() =>
      _size.isEmpty ? _camera : _engine?.onGround(_camera, _size) ?? _camera;

  /// Where [point] is on the map, in logical pixels from its top left, or
  /// null when it is not in front of the camera or no map has laid this
  /// controller out yet. Over raised ground it is where the ground there is
  /// drawn, as a marker stands on it.
  Offset? toScreen(LatLng point) => _size.isEmpty
      ? null
      : _ground.toScreen(worldX(point.longitude), worldY(point.latitude));

  /// [toScreen] of many [places] at once, for an app that draws them itself
  /// in every frame: x and y in turn, both NaN where [toScreen] is null. The
  /// answer is in [into] when that is as long as it has to be, so that a frame
  /// makes no garbage, and in a new list otherwise.
  Float32List toScreenAll(List<LatLng> places, [Float32List? into]) {
    final n = places.length;
    final out = into != null && into.length == n * 2
        ? into
        : Float32List(n * 2);
    if (_size.isEmpty) return out..fillRange(0, n * 2, double.nan);
    final ground = _ground, view = ground.view;
    for (var i = 0; i < n; i++) {
      final place = places[i];
      final shows = ground.sees(
        worldX(place.longitude),
        worldY(place.latitude),
      );
      out[i * 2] = shows ? view.outX : double.nan;
      out[i * 2 + 1] = shows ? view.outY : double.nan;
    }
    return out;
  }

  /// [places] as [worldToScreenAll] takes them: x and y in turn, in fractions
  /// of the Web Mercator world, x to the east from 180 west and y to the south
  /// from its top. The answer is in [into] when that is as long as it has to
  /// be, and in a new list otherwise.
  static Float64List toWorldAll(List<LatLng> places, [Float64List? into]) {
    final n = places.length;
    final out = into != null && into.length == n * 2
        ? into
        : Float64List(n * 2);
    for (final (i, place) in places.indexed) {
      out[i * 2] = worldX(place.longitude);
      out[i * 2 + 1] = worldY(place.latitude);
    }
    return out;
  }

  /// [toScreenAll] for places that stay while the camera moves, or that an app
  /// moves itself: [world] holds them as [toWorldAll] gives them, so that no
  /// frame works that out again.
  ///
  /// Each place gives three numbers: x, y, and how far it is from the camera, 1
  /// for the middle of the map, 2 for twice as far. What lies on the ground
  /// looks as many times smaller, and what is further goes behind what is
  /// nearer. All three are NaN where the map does not show the place's ground:
  /// behind the camera, past the horizon and on the far side of the globe. Of
  /// the copies of the world that a flat map shows, it is the one nearest the
  /// middle.
  Float32List worldToScreenAll(Float64List world, [Float32List? into]) {
    final n = world.length ~/ 2;
    final out = into != null && into.length == n * 3
        ? into
        : Float32List(n * 3);
    if (_size.isEmpty) return out..fillRange(0, n * 3, double.nan);
    final ground = _ground, view = ground.view;
    final isFlat = view.globe == null;
    final end = isFlat ? view.horizonDepth : double.infinity;
    for (var i = 0; i < n; i++) {
      var x = world[i * 2];
      if (isFlat) x += (view.centerX - x).roundToDouble();
      final shows = ground.sees(x, world[i * 2 + 1]) && view.outDepth <= end;
      out[i * 3] = shows ? view.outX : double.nan;
      out[i * 3 + 1] = shows ? view.outY : double.nan;
      out[i * 3 + 2] = shows ? view.outDepth : double.nan;
    }
    return out;
  }

  /// The place on the ground at [position] on the map, or null where the
  /// screen shows sky or no map has laid this controller out yet.
  LatLng? toLatLng(Offset position) {
    if (_size.isEmpty) return null;
    final at = _ground.toGround(position);
    if (at == null) return null;
    return LatLng(latitudeAt(at.y), longitudeAt(at.x - at.x.floorToDouble()));
  }

  /// What the map shows at [point]: the features the style draws within
  /// [radius] logical pixels of it, topmost first, only those of the style
  /// layers [layers] names when given. It reads the tiles off the UI
  /// thread, so it answers a moment later, and nothing before the map has
  /// drawn its first frame.
  Future<List<VmapFeature>> featuresAt(
    LatLng point, {
    double radius = 6,
    List<String>? layers,
  }) =>
      _engine?.featuresAt(point, radius: radius, layers: layers) ??
      Future.value(const []);

  /// What the map shows inside [bounds]: the features the style draws that
  /// touch it, topmost first, only those of the style layers [layers] names
  /// when given.
  Future<List<VmapFeature>> featuresIn(
    VmapBounds bounds, {
    List<String>? layers,
  }) => _engine?.featuresIn(bounds, layers: layers) ?? Future.value(const []);

  /// The zoom at which cluster [clusterId] of the clustered GeoJSON source
  /// named [source] comes apart, to zoom in on a tapped cluster. Null when
  /// there is no such cluster. A cluster's id is the `cluster_id` property
  /// of the feature [featuresAt] finds.
  Future<double?> clusterExpansionZoom(String source, int clusterId) =>
      _engine?.clusterExpansionZoom(source, clusterId) ?? Future.value();

  /// What cluster [clusterId] comes apart into at its expansion zoom.
  Future<List<VmapClusterMember>> clusterChildren(
    String source,
    int clusterId,
  ) => _engine?.clusterChildren(source, clusterId) ?? Future.value(const []);

  /// The points inside cluster [clusterId], [limit] of them from [offset].
  Future<List<VmapClusterMember>> clusterLeaves(
    String source,
    int clusterId, {
    int limit = 10,
    int offset = 0,
  }) =>
      _engine?.clusterLeaves(source, clusterId, limit: limit, offset: offset) ??
      Future.value(const []);

  /// Fetches every tile the style draws inside [bounds] at zooms [minZoom]
  /// to [maxZoom] into the map's cache directory, so that part of the map
  /// shows without a network: see [VmapEngine.downloadRegion]. Needs a
  /// [VmapCache], and a map that has loaded its style.
  @Deprecated('Use VmapOffline, which needs no map and keeps terrain too')
  Future<VmapDownload> downloadRegion(
    VmapBounds bounds, {
    required double minZoom,
    required double maxZoom,
    void Function(int done, int total)? onProgress,
    bool Function()? cancelled,
  }) {
    final engine = _engine;
    if (engine == null) {
      throw StateError('Give the controller to a Vmap before downloading');
    }
    return engine.downloadRegion(
      bounds,
      minZoom: minZoom,
      maxZoom: maxZoom,
      onProgress: onProgress,
      cancelled: cancelled,
    );
  }

  /// [to] kept to the limits, and to the world.
  VmapCamera _allowed(VmapCamera to) {
    var kept = _clamped(to);
    if (_size.height <= 0) return kept;
    if (_flat) kept = kept.constrained(_size.height);
    return _inBounds(kept);
  }

  VmapCamera _clamped(VmapCamera to) => to.copyWith(
    zoom: to.zoom.clamp(_leastZoom(to), _limits.maxZoom),
    pitch: to.pitch.clamp(0, math.min(_limits.maxPitch, MapView.maxPitch)),
  );

  /// The least zoom at the latitude of [at]: a globe keeps its size as it
  /// turns, which takes a smaller zoom nearer the poles.
  double _leastZoom(VmapCamera at) {
    final least = _limits.minZoom;
    if (_flat) return least;
    final globeness = _engine?.globenessAt(least) ?? 0;
    return least + globeness * Globe.zoomAdjustment(0, at.center.latitude);
  }

  VmapCamera _inBounds(VmapCamera camera) => switch (_limits.bounds) {
    final bounds? => camera.within(
      bounds,
      width: _size.width,
      height: _size.height,
      maxZoom: _limits.maxZoom,
      flat: _flat,
    ),
    null => camera,
  };

  void _set(VmapCamera to, VmapMoveReason reason) {
    _opening = null;
    _unplaced = false;
    final clamped = _allowed(to);
    final now = _clock.elapsedMicroseconds;
    if (_samples.isNotEmpty) {
      final (then, last) = _samples.last;
      if (now - then > 100000 || _isJump(last, clamped)) _samples.clear();
    }
    _samples.add((now, clamped));
    while (_samples.length > 2 && now - _samples.first.$1 > 100000) {
      _samples.removeAt(0);
    }
    if (clamped == _camera) return;
    _camera = clamped;
    _reason = reason;
    notifyListeners();
  }

  /// Whether [from] to [to] is further than one frame of a movement goes.
  bool _isJump(VmapCamera from, VmapCamera to) {
    final world = 512 * math.pow(2, math.min(from.zoom, to.zoom));
    final across = eastward(from.worldX, to.worldX) * world;
    final down = (to.worldY - from.worldY) * world;
    return (to.zoom - from.zoom).abs() > 1 ||
        math.max(across.abs(), down.abs()) > _size.longestSide;
  }

  /// Flies to [to] along a path that rises over long distances, as
  /// MapLibre's `flyTo` does. A camera already moving carries its speed
  /// into the flight. Completes with true when the camera arrives, and with
  /// false when another move or a touch stops it on the way.
  ///
  /// Where the system asks for less motion it jumps there instead, as the
  /// other animated moves do.
  Future<bool> flyTo(VmapCamera to, {Duration? duration}) {
    final path = FlyPath(
      _camera,
      to,
      width: math.max(_size.width, 1),
      height: math.max(_size.height, 1),
    );
    return _run(
      _Motion(duration ?? path.duration, (t) => path.at(Curves.ease.exact(t))),
    );
  }

  /// Eases straight to [to]: every part of the camera together, along
  /// [curve], MapLibre's default easing unless given. Completes as [flyTo]
  /// does.
  Future<bool> easeTo(
    VmapCamera to, {
    Duration duration = const Duration(milliseconds: 500),
    Curve curve = Curves.ease,
  }) {
    final from = _camera;
    final turn = _turn(from.bearing, to.bearing);
    final east = eastward(from.worldX, to.worldX);
    return _run(
      _Motion(duration, (t) {
        final k = curve.exact(t);
        double mix(double a, double b) => a + (b - a) * k;
        return cameraAt(
          x: from.worldX + east * k,
          y: mix(from.worldY, to.worldY),
          zoom: mix(from.zoom, to.zoom),
          bearing: from.bearing + turn * k,
          pitch: mix(from.pitch, to.pitch),
          roll: mix(from.roll, to.roll),
          padding: EdgeInsets.lerp(from.padding, to.padding, k)!,
          fieldOfView: mix(from.fieldOfView, to.fieldOfView),
        );
      }),
      following: _keepsFollowing(to),
    );
  }

  /// Moves the camera so [bounds] fills the map inside [padding], on top of
  /// the camera's own padding, looking straight down with the bearing it
  /// has, no deeper than [maxZoom]. With a [duration] it eases there, else
  /// it jumps. Completes as [flyTo] does.
  ///
  /// Called before the map is on screen, the map opens on [bounds]:
  /// `VmapController()..fitBounds(city)`.
  Future<bool> fitBounds(
    VmapBounds bounds, {
    EdgeInsets padding = EdgeInsets.zero,
    double? maxZoom,
    Duration? duration,
  }) {
    final to = cameraFor(bounds, padding: padding, maxZoom: maxZoom);
    if (duration == null || _size.isEmpty) {
      camera = to;
      if (_size.isEmpty) {
        _opening = (bounds: bounds, padding: padding, maxZoom: maxZoom);
      }
      return Future.value(true);
    }
    return easeTo(to, duration: duration);
  }

  /// The camera [fitBounds] moves to.
  VmapCamera cameraFor(
    VmapBounds bounds, {
    EdgeInsets padding = EdgeInsets.zero,
    double? maxZoom,
  }) {
    final west = worldX(bounds.southWest.longitude);
    var east = worldX(bounds.northEast.longitude);
    if (east < west) east += 1;
    final north = worldY(bounds.northEast.latitude);
    final south = worldY(bounds.southWest.latitude);
    final rad = _camera.bearing * math.pi / 180;
    final cos = math.cos(rad).abs(), sin = math.sin(rad).abs();
    final spanX = east - west, spanY = (south - north).abs();
    final turnedX = spanX * cos + spanY * sin;
    final turnedY = spanX * sin + spanY * cos;
    final room = _size.isEmpty ? const Size(512, 512) : _size;
    final inset = _camera.padding + padding;
    final width = math.max(1.0, room.width - inset.horizontal);
    final height = math.max(1.0, room.height - inset.vertical);
    var zoom = math.min(
      math.log(width / math.max(turnedX * 512, 1e-9)) / math.ln2,
      math.log(height / math.max(turnedY * 512, 1e-9)) / math.ln2,
    );
    zoom = math.min(zoom, maxZoom ?? _limits.maxZoom);
    // The camera looks at the middle inside its own padding; the bounds go
    // to the middle inside both paddings, this far from it on the screen.
    final ox = (padding.left - padding.right) / 2;
    final oy = (padding.top - padding.bottom) / 2;
    final world = 512 * math.pow(2, zoom);
    final c = math.cos(rad), s = math.sin(rad);
    return cameraAt(
      x: (west + east) / 2 - (ox * c - oy * s) / world,
      y: (north + south) / 2 - (ox * s + oy * c) / world,
      zoom: zoom,
      bearing: _camera.bearing,
      padding: _camera.padding,
      fieldOfView: _camera.fieldOfView,
    );
  }

  /// [from] moved by [step].
  VmapCamera _stepped(VmapCamera from, MapGestureStep step) {
    final (a, b) = (step.from, step.to);
    return _turned(
      a == null || b == null || isFollowing ? from : _grip.drag(from, a, b),
      step,
    );
  }

  /// [from] zoomed, turned and tilted by [step]. A zoom the limits cut short
  /// moves the map no further than it zooms.
  VmapCamera _turned(VmapCamera from, MapGestureStep step) {
    var at = from;
    if (step.zoomBy != 0 || step.turn != 0) {
      final zoom = step.zoomBy == 0
          ? at.zoom
          : _allowed(at.copyWith(zoom: at.zoom + step.zoomBy)).zoom;
      final anchor = isFollowing ? null : step.anchor;
      at = anchor == null
          ? at.copyWith(
              zoom: zoom,
              bearing: normalBearing(at.bearing + step.turn),
            )
          : _grip.zoomAbout(at, anchor, zoom: zoom, turn: step.turn);
    }
    if (step.tilt != 0) at = at.copyWith(pitch: at.pitch + step.tilt);
    return at;
  }

  _Following? _following;

  /// Whether the map goes along with something: see [follow].
  bool get isFollowing => _following != null;

  /// Keeps [place] in the middle of the map as it moves, and with [bearing]
  /// turns the map that way up, in degrees clockwise from north. It eases
  /// there first, and then stands where they say each time they change: for
  /// a smooth ride let them change every frame, as an animation from one
  /// known place to the next does.
  ///
  /// The user can zoom, tilt and turn meanwhile, around the middle, and so
  /// can the app, by [easeTo] or [camera] with the centre the camera has. The
  /// future completes once the map no longer follows: the user dragged it
  /// away, the app moved it elsewhere or called [stop], or the map is gone.
  Future<void> follow(
    ValueListenable<LatLng> place, {
    ValueListenable<double>? bearing,
  }) {
    stop();
    final following = _following = _Following(this, place, bearing);
    unawaited(following.start());
    return following.ended.future;
  }

  /// Whether [to] leaves the middle of the map to the place followed.
  bool _keepsFollowing(VmapCamera to) =>
      (_following?._there ?? false) && to.center == _camera.center;

  void _unfollow({bool quietly = false}) {
    final following = _following;
    if (following == null) return;
    _following = null;
    following.end();
    if (!quietly) notifyListeners();
  }

  /// Asks again at once for what could not be loaded, rather than after the
  /// rest the map takes: for a button beside an error.
  void retry() => _engine?.retry();

  void _told() {
    _placed = true;
    notifyListeners();
    _placed = false;
  }

  /// Stops any animation where it is, and following with [follow].
  void stop() {
    _unfollow();
    _halt();
    if (_stopZoom()) notifyListeners();
  }

  void _halt({bool quietly = false}) {
    final motion = _motion;
    if (motion == null) return;
    _motion = null;
    _ticker?.stop();
    if (!motion.done.isCompleted) motion.done.complete(false);
    if (!quietly) notifyListeners();
  }

  Future<bool> _run(
    _Motion motion, {
    VmapMoveReason reason = VmapMoveReason.code,
    bool carry = true,
    bool following = false,
  }) {
    final speed = carry && !isFollowing ? _velocity : _still;
    if (reason == VmapMoveReason.code) _letGo();
    if (reason == VmapMoveReason.code && !following) _unfollow();
    _halt();
    final ticker = _ticker;
    if (ticker == null || !_animates || motion.duration == Duration.zero) {
      _set(motion.at(1), reason);
      return Future.value(true);
    }
    final running = _motion = _isStill(speed) ? motion : motion.carrying(speed);
    _motionReason = reason;
    _motionLeft = _camera;
    _motionWas = running.at(0);
    _motionMoved = false;
    ticker.start(_engine?.frames);
    return running.done.future;
  }

  void _tick(Duration elapsed) {
    final motion = _motion;
    if (motion == null) return;
    final t = motion.duration.inMicroseconds == 0
        ? 1.0
        : (elapsed.inMicroseconds / motion.duration.inMicroseconds).clamp(
            0.0,
            1.0,
          );
    final next = motion.at(t);
    final was = _motionWas ?? next;
    _motionWas = next;
    if (_camera != _motionLeft) _motionMoved = true;
    _set(
      _motionMoved ? _movedBy(_camera, was, next) : next,
      _motionMoved ? _reason : _motionReason,
    );
    _motionLeft = _camera;
    if (t < 1) return;
    if (!motion.done.isCompleted) motion.done.complete(true);
    if (identical(motion, _motion)) _halt();
  }

  /// [camera] moved as the animation's path moved from [from] to [to] in
  /// one frame: a slide by as many screen pixels at [camera]'s zoom, and
  /// the same change of all else.
  static VmapCamera _movedBy(
    VmapCamera camera,
    VmapCamera from,
    VmapCamera to,
  ) {
    double wrapped(double d) => d - (d + 0.5).floorToDouble();
    final scale = math.pow(2, from.zoom - camera.zoom).toDouble();
    return cameraAt(
      x: camera.worldX + wrapped(to.worldX - from.worldX) * scale,
      y: camera.worldY + (to.worldY - from.worldY) * scale,
      zoom: camera.zoom + to.zoom - from.zoom,
      bearing: normalBearing(camera.bearing + to.bearing - from.bearing),
      pitch: camera.pitch + to.pitch - from.pitch,
      roll: camera.roll + to.roll - from.roll,
      padding: to.padding == from.padding ? camera.padding : to.padding,
      fieldOfView: camera.fieldOfView + to.fieldOfView - from.fieldOfView,
    );
  }

  @override
  void dispose() {
    _unfollow(quietly: true);
    _halt(quietly: true);
    super.dispose();
  }
}

/// What a [Vmap] sets on its controller; not part of the public API.
extension VmapControllerHost on VmapController {
  void attach({
    required MotionTicker? ticker,
    required VmapLimits limits,
    required bool animates,
    required VmapEngine? engine,
    bool Function() stopZoom = VmapController._noZoom,
  }) {
    _stopZoom = stopZoom;
    if (!identical(ticker, _ticker)) {
      _ticker?.stop();
      if (_motion case final motion?) {
        _motion = null;
        if (!motion.done.isCompleted) motion.done.complete(false);
        _afterFrame(_told);
      }
    }
    _ticker = ticker;
    _animates = animates;
    _engine = engine;
    if (limits == _limits) return;
    _limits = limits;
    if (!_size.isEmpty) _afterFrame(() => _set(_camera, _reason));
  }

  /// Ends the user's hold on the ground once the map has come to rest.
  /// Returns whether that gave the camera another name for what it sees,
  /// which listeners have then heard.
  bool settle() => _settle();

  void _afterFrame(VoidCallback then) =>
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (_engine != null) then();
      });

  /// Leaves the map [ticker] is of, unless another map has the controller
  /// already.
  void detach(MotionTicker ticker) {
    if (!identical(ticker, _ticker)) return;
    _unfollow(quietly: true);
    _halt(quietly: true);
    _letGo();
    _stopZoom = VmapController._noZoom;
    _ticker = null;
    _engine = null;
  }

  /// Opens the map at [to], or on [bounds] inside [padding], unless the
  /// controller has a place of its own already.
  void openAt(
    VmapCamera to, {
    VmapBounds? bounds,
    EdgeInsets padding = EdgeInsets.zero,
  }) {
    if (!_unplaced) return;
    _unplaced = false;
    final before = _camera;
    _camera = to;
    if (bounds != null) {
      _camera = cameraFor(bounds, padding: padding);
      _opening = (bounds: bounds, padding: padding, maxZoom: null);
    }
    if (_camera != before) _afterFrame(_told);
  }

  /// Notes the map's [size]. It may turn out where the camera opens, or
  /// that it now shows more than the limits allow: the map drawn next has it
  /// right, and listeners, which cannot be told while widgets are built,
  /// hear after the frame.
  void layout(Size size, {required bool flat}) {
    if (size == _size && flat == _flat) return;
    final first = _size.isEmpty;
    final unrolled = !_flat && flat && (_engine?.styleLoaded ?? false);
    _size = size;
    _flat = flat;
    if (size.isEmpty) return;
    final before = _camera;
    if (first) _camera = _clamped(_camera);
    if (_opening case final opening?) {
      _opening = null;
      _camera = _allowed(
        cameraFor(
          opening.bounds,
          padding: opening.padding,
          maxZoom: opening.maxZoom,
        ),
      );
    } else {
      // A place on the globe may lie outside the flat map.
      _camera = unrolled ? _allowed(_camera) : _inBounds(_camera);
    }
    if (_camera != before) _afterFrame(_told);
  }

  /// Whether listeners are hearing of a place the map's size gave the camera,
  /// which is nobody's move.
  bool get placed => _placed;

  GroundView get ground => _ground;

  /// How many of vmap's own controls follow places of the map, as markers
  /// do.
  int get followers => _followers;
  set followers(int value) => _followers = value;
  void tick(Duration elapsed) => _tick(elapsed);

  /// Zooms to the whole level [by] levels on, as the user's move.
  void zoomLevels(int by) {
    final to = destination ?? camera;
    gestureTarget.ease(
      MapGestureStep(zoomBy: to.zoom.roundToDouble() + by - camera.zoom),
      const Duration(milliseconds: 300),
    );
  }

  /// What gestures on the map move.
  MapGestureTarget get gestureTarget => _GestureTarget(this);
}

class _GestureTarget implements MapGestureTarget {
  _GestureTarget(this._c);

  final VmapController _c;

  @override
  Size get size => _c._size;

  @override
  Offset get centre {
    final (:x, :y) = _c._view.screenCenter;
    return Offset(x, y);
  }

  @override
  double get zoom => _c._camera.zoom;

  @override
  double get minZoom => _c._leastZoom(_c._camera);

  @override
  double get maxZoom => _c._limits.maxZoom;

  @override
  bool get isMoving => _c.isMoving;

  @override
  void stop() {
    _c._following?.held();
    _c._halt();
  }

  @override
  void jump(MapGestureStep step) {
    if (_c._following case final following? when !following.gives(step)) {
      _c._unfollow();
    }
    if (_c._motionReason == VmapMoveReason.code && !_c.isFollowing) _c._halt();
    _c._hold();
    // Zooming in goes towards the ground in view, not to the height held.
    if (step.zoomBy > 0) _c._camera = _c._grounded();
    _c._set(_c._stepped(_c._camera, step), VmapMoveReason.gesture);
  }

  @override
  void ease(
    MapGestureStep step,
    Duration duration, {
    Curve curve = Curves.ease,
  }) {
    _c._hold();
    final start = _c._camera = _c._grounded();
    unawaited(
      _c._run(
        _Motion(
          duration,
          (t) => _c._stepped(start, step.scaled(curve.exact(t))),
        ),
        reason: VmapMoveReason.gesture,
      ),
    );
  }

  @override
  void glide(MapGlide glide) {
    if (!_c._animates || _c.isFollowing) return;
    _c._hold();
    final start = _c._camera;
    final whole = glide.at(1);
    final by = whole.to! - whole.from!, far = by.distance;
    final slid = _c._grip.slide(start, glide.focal, by);
    unawaited(
      _c._run(
        _Motion(glide.duration, (t) {
          final step = glide.at(t);
          final gone = far == 0 ? 0.0 : (step.to! - step.from!).distance / far;
          return _c._turned(slid(gone), step);
        }),
        reason: VmapMoveReason.gesture,
        carry: false,
      ),
    );
  }
}

class _Motion {
  _Motion(this.duration, this.at);

  final Duration duration;
  final VmapCamera Function(double t) at;
  final done = Completer<bool>();

  /// The same motion, with the speed the camera had when it began fading
  /// out of it: it leaves at that speed and arrives exactly where it would
  /// have.
  _Motion carrying(_Velocity v) {
    final seconds = duration.inMicroseconds / 1e6;
    return _Motion(duration, (t) {
      final base = at(t);
      if (t >= 1) return base;
      final s = t * seconds;
      final k = s * math.exp(-s / MapGlide.glideSeconds) * (1 - t);
      return cameraAt(
        x: base.worldX + v.x * k,
        y: base.worldY + v.y * k,
        zoom: base.zoom + v.zoom * k,
        bearing: base.bearing + v.bearing * k,
        pitch: base.pitch + v.pitch * k,
        roll: base.roll,
        padding: base.padding,
        fieldOfView: base.fieldOfView,
      );
    });
  }
}
