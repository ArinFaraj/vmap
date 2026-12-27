import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:latlong2/latlong.dart' show LatLng;

import '../access/less_motion.dart';
import '../access/words.dart';
import '../camera/ground.dart';
import '../camera/map_camera.dart';
import '../camera/mercator.dart';
import '../engine.dart';
import '../terrain/terrain.dart' show earthCircumference;
import '../widget/vmap_controller.dart';
import 'control_look.dart';

/// Where the user is, as the app's own location plugin tells it.
@immutable
class VmapPosition {
  /// The user at [point].
  const VmapPosition(this.point, {this.accuracy = 0, this.heading});

  final LatLng point;

  /// How far off [point] may be, in metres.
  final double accuracy;

  /// Which way the user faces or goes, in degrees clockwise from north, or
  /// null when it is not known.
  final double? heading;

  @override
  bool operator ==(Object other) =>
      other is VmapPosition &&
      other.point == point &&
      other.accuracy == accuracy &&
      other.heading == heading;

  @override
  int get hashCode => Object.hash(point, accuracy, heading);
}

/// How the map goes along with the user.
enum VmapFollow {
  /// It stays where it is.
  none,

  /// It keeps the user in the middle.
  position,

  /// It keeps the user in the middle and the way they face up.
  heading,
}

/// The user's place on the map: a dot, the way they face, and a circle on
/// the ground as wide as the position is unsure.
///
/// The positions come from the app, so vmap asks for no permission and
/// brings no plugin. Lay it over the map in a [Stack], given the map's
/// controller; it takes no taps.
///
/// ```dart
/// // In the state, made once.
/// late final positions = Geolocator.getPositionStream().map(
///   (p) => VmapPosition(
///     LatLng(p.latitude, p.longitude),
///     accuracy: p.accuracy,
///     heading: p.heading,
///   ),
/// );
///
/// Stack(children: [
///   Vmap(controller: controller),
///   VmapUserLocation(controller, positions: positions),
/// ])
/// ```
class VmapUserLocation extends StatefulWidget {
  /// The user's place on the map [controller] moves.
  const VmapUserLocation(
    this.controller, {
    required this.positions,
    this.follow = VmapFollow.none,
    this.onFollowEnded,
    this.look,
    this.staleAfter = const Duration(seconds: 30),
    this.glide = const Duration(milliseconds: 900),
    this.onError,
    this.semanticLabel,
    super.key,
  });

  final VmapController controller;

  /// The user's positions as they come. Keep the same stream from build to
  /// build: another one is listened to afresh.
  final Stream<VmapPosition> positions;

  /// Whether the map goes along with the user.
  final VmapFollow follow;

  /// Called when the map no longer follows because it was moved away from
  /// the user, by a finger or from code. Set [follow] to [VmapFollow.none]
  /// here, and back to follow again.
  final VoidCallback? onFollowEnded;

  /// Its colours, which follow the map's background when null.
  final VmapControlLook? look;

  /// How long the last position counts. After that, and once [positions]
  /// fails, the place is drawn as a grey ring.
  final Duration staleAfter;

  /// How long the dot takes from one position to the next.
  final Duration glide;

  /// Told what [positions] fails with, such as a permission taken back.
  final void Function(Object error)? onError;

  /// What screen readers call the user's place, in place of what [VmapWords]
  /// has.
  final String? semanticLabel;

  @override
  State<VmapUserLocation> createState() => _VmapUserLocationState();
}

/// A position in fractions of the world, between two that came.
@immutable
class _Place {
  const _Place(this.x, this.y, this.accuracy, this.heading);

  _Place.of(VmapPosition p)
    : x = worldX(p.point.longitude),
      y = worldY(p.point.latitude),
      accuracy = p.accuracy.isFinite ? math.max(p.accuracy, 0) : 0,
      heading = p.heading?.isFinite ?? false ? p.heading : null;

  final double x, y, accuracy;
  final double? heading;

  LatLng get point => LatLng(latitudeAt(y), longitudeAt(x - x.floor()));

  _Place toward(_Place to, double t) {
    final from = heading, end = to.heading;
    return _Place(
      x + eastward(x, to.x) * t,
      y + (to.y - y) * t,
      accuracy + (to.accuracy - accuracy) * t,
      from == null || end == null
          ? end
          : from + ((end - from + 180) % 360 - 180) * t,
    );
  }
}

class _VmapUserLocationState extends State<VmapUserLocation>
    with SingleTickerProviderStateMixin {
  late final AnimationController _glide =
      AnimationController(vsync: this, duration: widget.glide)
        ..addListener(_step)
        ..addStatusListener((status) {
          if (status.isCompleted) _tell();
        });
  final ValueNotifier<_Place?> _shown = ValueNotifier(null);
  _Place? _from, _to;
  StreamSubscription<VmapPosition>? _heard;
  Timer? _staleTimer;
  bool _stale = false;

  /// Where a screen reader finds the user on the map, read a moment after the
  /// map and the user have come to rest.
  final ValueNotifier<Offset?> _at = ValueNotifier(null);
  Timer? _telling;

  void _tell() {
    if (!SemanticsBinding.instance.semanticsEnabled || !mounted) return;
    _telling?.cancel();
    _telling = Timer(const Duration(milliseconds: 250), () {
      final place = _shown.value;
      final size = widget.controller.gestureTarget.size;
      final at = place == null || widget.controller.isMoving
          ? null
          : widget.controller.ground.toScreen(place.x, place.y);
      if (widget.controller.isMoving) return _tell();
      _at.value = at != null && size.contains(at) ? at : null;
    });
  }

  /// Whether the map goes along now: asked to, and not moved away since.
  bool _following = false;

  /// Whether the camera is moved from here.
  bool _ours = false;

  /// How far from the middle the user may be, in logical pixels, before the
  /// map counts as moved away: a pinch does not hold the middle quite still.
  static const _slack = 32.0;

  @override
  void initState() {
    super.initState();
    _listen();
    widget.controller
      ..addListener(_moved)
      ..followers += 1;
    _following = widget.follow != VmapFollow.none;
    SemanticsBinding.instance.addSemanticsEnabledListener(_tell);
  }

  @override
  void didUpdateWidget(VmapUserLocation old) {
    super.didUpdateWidget(old);
    _glide.duration = widget.glide;
    if (!identical(old.controller, widget.controller)) {
      old.controller
        ..removeListener(_moved)
        ..followers -= 1;
      widget.controller
        ..addListener(_moved)
        ..followers += 1;
    }
    if (old.positions != widget.positions) {
      unawaited(_heard?.cancel());
      _listen();
    }
    if (old.follow != widget.follow) {
      _following = widget.follow != VmapFollow.none;
      if (_following) unawaited(_goThere());
    }
  }

  @override
  void dispose() {
    unawaited(_heard?.cancel());
    SemanticsBinding.instance.removeSemanticsEnabledListener(_tell);
    _staleTimer?.cancel();
    _telling?.cancel();
    _at.dispose();
    widget.controller
      ..removeListener(_moved)
      ..followers -= 1;
    _glide.dispose();
    _shown.dispose();
    super.dispose();
  }

  void _listen() =>
      _heard = widget.positions.listen(_arrived, onError: _failed);

  void _failed(Object error) {
    _staleTimer?.cancel();
    if (!_stale) setState(() => _stale = true);
    widget.onError?.call(error);
  }

  void _arrived(VmapPosition position) {
    if (!position.point.latitude.isFinite ||
        !position.point.longitude.isFinite) {
      return;
    }
    _staleTimer?.cancel();
    _staleTimer = Timer(widget.staleAfter, () {
      if (mounted) setState(() => _stale = true);
    });
    if (_stale) setState(() => _stale = false);
    final to = _to = _Place.of(position), from = _shown.value;
    if (from == null) {
      _shown.value = to;
      _tell();
      if (_following) unawaited(_goThere());
      return;
    }
    // Too far to be a way walked or driven, such as the first good fix.
    final world = 512 * math.pow(2, widget.controller.camera.zoom);
    final far =
        math.max(eastward(from.x, to.x).abs(), (to.y - from.y).abs()) * world >
        2000;
    if (far || asksForLessMotion(context)) {
      _glide.stop();
      _shown.value = to;
      _tell();
      _keepUp();
      return;
    }
    _from = from;
    unawaited(_glide.forward(from: 0));
  }

  void _step() {
    final from = _from, to = _to;
    if (from == null || to == null) return;
    _shown.value = from.toward(to, _glide.value);
    _keepUp();
  }

  VmapCamera _cameraAt(_Place place) {
    final camera = widget.controller.camera;
    return camera.copyWith(
      center: place.point,
      bearing: widget.follow == VmapFollow.heading ? place.heading : null,
    );
  }

  Future<void> _goThere() async {
    final place = _to;
    if (place == null || _ours) return;
    _ours = true;
    final arrived = await widget.controller.easeTo(_cameraAt(place));
    _ours = false;
    if (!mounted) return;
    // The user may have gone on meanwhile.
    arrived ? _keepUp() : _moved();
  }

  void _keepUp() {
    final place = _shown.value;
    if (!_following || _ours || place == null) return;
    _ours = true;
    widget.controller.camera = _cameraAt(place);
    _ours = false;
  }

  void _moved() {
    _tell();
    final place = _shown.value;
    if (!_following || _ours || place == null) return;
    final camera = widget.controller.camera;
    final world = 512 * math.pow(2, camera.zoom);
    final x = eastward(worldX(camera.center.longitude), place.x) * world;
    final y = (worldY(camera.center.latitude) - place.y) * world;
    if (x * x + y * y <= _slack * _slack) return;
    _following = false;
    widget.onFollowEnded?.call();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Stack(
      fit: StackFit.expand,
      children: [
        _drawn(),
        ValueListenableBuilder(
          valueListenable: _at,
          builder: (context, at, _) => at == null
              ? const SizedBox.shrink()
              : Positioned.fromRect(
                  rect: Rect.fromCircle(center: at, radius: 22),
                  child: Semantics(
                    container: true,
                    label:
                        widget.semanticLabel ??
                        (_stale
                            ? VmapWords.of(context).lastLocation
                            : VmapWords.of(context).location),
                  ),
                ),
        ),
      ],
    ),
  );

  Widget _drawn() => ControlLookBuilder(
    controller: widget.controller,
    look: widget.look,
    builder: (context, look, engine) => RepaintBoundary(
      child: ClipRect(
        child: CustomPaint(
          size: Size.infinite,
          painter: _LocationPainter(
            widget.controller,
            engine,
            _shown,
            look,
            _stale,
          ),
        ),
      ),
    ),
  );
}

class _LocationPainter extends CustomPainter {
  _LocationPainter(
    this.controller,
    this.engine,
    this.shown,
    this.look,
    this.stale,
  ) : super(repaint: Listenable.merge([controller, engine, shown]));

  final VmapController controller;

  /// Draws the ground the user stands on, which can rise while the camera
  /// rests.
  final VmapEngine? engine;
  final ValueListenable<_Place?> shown;
  final VmapControlLook look;
  final bool stale;

  static const _dot = 7.0, _ring = 10.0, _beam = 38.0;
  static const _corners = 48;

  late final Color _color = stale ? look.stale : look.location;
  late final Paint _beamPaint = Paint()
    ..shader = RadialGradient(
      colors: [
        _color.withValues(alpha: 0.65),
        _color.withValues(alpha: 0.3),
        _color.withValues(alpha: 0),
      ],
      stops: const [0.2, 0.55, 1],
    ).createShader(Rect.fromCircle(center: Offset.zero, radius: _beam));

  @override
  void paint(Canvas canvas, Size size) {
    final place = shown.value;
    if (place == null || size.isEmpty) return;
    final ground = controller.ground;
    final at = ground.toScreen(place.x, place.y);
    if (at == null) return;
    final paint = Paint();
    _unsure(canvas, ground, place, paint);
    final around = Rect.fromCircle(center: at, radius: _beam);
    if (!(Offset.zero & size).overlaps(around)) return;
    final showing = ground.showing(place.x, place.y);
    if (showing < 1) {
      canvas.saveLayer(
        around,
        Paint()..color = Color.fromRGBO(0, 0, 0, showing),
      );
    }
    if (place.heading case final heading? when !stale) {
      final a = heading * math.pi / 180;
      final step = 4 / (512 * math.pow(2, controller.camera.zoom));
      final ahead = ground.toScreen(
        place.x + math.sin(a) * step,
        place.y - math.cos(a) * step,
      );
      if (ahead != null && ahead != at) {
        canvas
          ..save()
          ..translate(at.dx, at.dy)
          ..drawArc(
            Rect.fromCircle(center: Offset.zero, radius: _beam),
            (ahead - at).direction - 0.5,
            1,
            true,
            _beamPaint,
          )
          ..restore();
      }
    }
    canvas
      ..drawCircle(
        at + const Offset(0, 1),
        _ring + 1,
        paint
          ..color = look.shadow
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
      )
      ..drawCircle(
        at,
        _ring,
        paint
          ..maskFilter = null
          ..color = const Color(0xFFFFFFFF),
      )
      // Told from a fresh place by its shape, not its colour alone.
      ..drawCircle(
        at,
        stale ? _dot - 1.75 : _dot,
        paint
          ..style = stale ? PaintingStyle.stroke : PaintingStyle.fill
          ..strokeWidth = 3.5
          ..color = _color,
      );
    if (showing < 1) canvas.restore();
  }

  /// The circle on the ground the user is somewhere in, laid down with the
  /// map, unless the dot covers it.
  void _unsure(Canvas canvas, GroundView ground, _Place place, Paint paint) {
    final r =
        place.accuracy /
        (earthCircumference * math.cos(latitudeAt(place.y) * math.pi / 180));
    if (r * 512 * math.pow(2, controller.camera.zoom) <= _ring) return;
    final points = <Offset>[];
    for (var i = 0; i < _corners; i++) {
      final a = i * 2 * math.pi / _corners;
      final p = ground.toScreen(
        place.x + math.cos(a) * r,
        place.y + math.sin(a) * r,
      );
      // It reaches behind the camera or the globe.
      if (p == null || p.distanceSquared > 1e10) return;
      points.add(p);
    }
    final ring = Path()..addPolygon(points, true);
    canvas
      ..drawPath(ring, paint..color = _color.withValues(alpha: 0.14))
      ..drawPath(
        ring,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = _color.withValues(alpha: 0.45),
      );
  }

  @override
  bool shouldRepaint(_LocationPainter old) =>
      old.controller != controller ||
      old.engine != engine ||
      old.shown != shown ||
      old.look != look ||
      old.stale != stale;
}
