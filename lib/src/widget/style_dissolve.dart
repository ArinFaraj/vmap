import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:latlong2/latlong.dart';

import '../engine.dart';
import 'page_still.dart';
import 'vmap_controller.dart';

/// Lays the last picture of a map over it as another style takes its place,
/// and lets it dissolve once the tiles of the new one are drawn. Without it
/// the map is empty for the moment that takes.
///
/// The picture lies on the ground: it moves along with a map that moves.
class StyleDissolve extends StatefulWidget {
  const StyleDissolve({
    required this.engine,
    required this.controller,
    required this.map,
    required this.devicePixelRatio,
    super.key,
  });

  final VmapEngine engine;
  final VmapController controller;

  /// The [MapBoundary] that shows the map, or what [ShowsInPage].
  final GlobalKey map;
  final double devicePixelRatio;

  @override
  State<StyleDissolve> createState() => _StyleDissolveState();
}

class _StyleDissolveState extends State<StyleDissolve>
    with SingleTickerProviderStateMixin {
  /// The longest the old picture waits for the tiles of the new style.
  static const _waits = Duration(milliseconds: 600);

  late final AnimationController _gone = AnimationController(vsync: this)
    ..addStatusListener((status) {
      if (status.isCompleted) _drop();
    });
  late final CurvedAnimation _eased = CurvedAnimation(
    parent: _gone,
    curve: Curves.easeInOut,
  );

  _Lying? _picture;

  /// The picture in a page that shows the map in elements of its own.
  (PageStill, _Ground)? _still;
  Timer? _waited;

  Duration get _fades => widget.engine.config.rendering.styleFade;

  @override
  void initState() {
    super.initState();
    _listen(widget);
  }

  void _listen(StyleDissolve to) {
    to.engine
      ..onRestyle = _hold
      ..addListener(_look);
    to.controller.addListener(_moveStill);
  }

  void _unlisten(StyleDissolve from) {
    from.controller.removeListener(_moveStill);
    from.engine.removeListener(_look);
    if (from.engine.onRestyle == _hold) from.engine.onRestyle = null;
    from.engine.covered = false;
    _waited?.cancel();
    _still?.$1.remove();
    _still = null;
    _picture?.image.dispose();
    _picture = null;
  }

  @override
  void didUpdateWidget(StyleDissolve old) {
    super.didUpdateWidget(old);
    if (old.engine == widget.engine && old.controller == widget.controller) {
      return;
    }
    _unlisten(old);
    _listen(widget);
  }

  @override
  void dispose() {
    _unlisten(widget);
    _eased.dispose();
    _gone.dispose();
    super.dispose();
  }

  void _moveStill() {
    if (_still case (final still, final ground)?) {
      if (ground.now(widget.controller) case final matrix?) still.move(matrix);
    }
  }

  /// Takes the picture on the screen, as the engine is about to draw with
  /// another style.
  void _hold() {
    if (_fades == Duration.zero || !TickerMode.valuesOf(context).enabled) {
      return;
    }
    final size = widget.controller.gestureTarget.size;
    if (size.isEmpty) return;
    final ground = _Ground(size, widget.controller);
    if (widget.map.currentState case final ShowsInPage map) {
      // One that still waits stays: what is under it is not whole yet. One
      // that dissolves goes on doing so, under the new one.
      if (!widget.engine.covered || _still == null) {
        final still = map.still();
        if (still == null) return;
        _still = (still, ground);
      }
    } else {
      final map = widget.map.currentContext?.findRenderObject();
      final shown = map is RenderMapBoundary
          ? map.picture(widget.devicePixelRatio)
          : null;
      if (shown == null) return;
      _holdPicture(shown, ground);
    }
    widget.engine.covered = true;
    _waited?.cancel();
    _waited = Timer(_waits, _dissolve);
  }

  /// Keeps [shown], with what is left of a picture that still dissolves.
  void _holdPicture(ui.Image shown, _Ground ground) {
    var image = shown;
    if (_picture case final before?) {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder)
        ..drawImage(shown, Offset.zero, Paint())
        ..scale(widget.devicePixelRatio);
      before.paint(canvas, widget.controller, _eased.value);
      final both = recorder.endRecording();
      image = both.toImageSync(shown.width, shown.height);
      both.dispose();
      shown.dispose();
      before.image.dispose();
    }
    setState(() => _picture = _Lying(image, ground));
    _gone.value = 0;
  }

  /// After each frame of the map: the picture goes once what is under it is
  /// whole.
  void _look() {
    if (!widget.engine.covered) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !widget.engine.covered) return;
      final stats = widget.engine.stats;
      if (!stats.preparing && stats.tilesLoading == 0) _dissolve();
    });
  }

  void _dissolve() {
    _waited?.cancel();
    widget.engine.covered = false;
    if (_still case final still?) {
      still.$1.dissolve(_fades);
      _waited = Timer(_fades, () => _still = null);
    }
    if (_picture == null) return;
    _gone
      ..duration = _fades
      ..forward(from: 0);
  }

  void _drop() {
    final image = _picture?.image;
    if (image == null) return;
    setState(() => _picture = null);
    image.dispose();
  }

  @override
  Widget build(BuildContext context) => switch (_picture) {
    null => const SizedBox.shrink(),
    final picture => IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _DissolvePainter(picture, widget.controller, _eased),
        ),
      ),
    ),
  };
}

/// Shows the map apart from what lies over it, and gives a picture of it.
class MapBoundary extends SingleChildRenderObjectWidget {
  const MapBoundary({super.key, super.child});

  @override
  RenderMapBoundary createRenderObject(BuildContext context) =>
      RenderMapBoundary();
}

class RenderMapBoundary extends RenderRepaintBoundary {
  /// What was painted last, also when it is about to be painted again, or
  /// null before the first time.
  ui.Image? picture(double pixelRatio) => switch (layer) {
    final OffsetLayer layer when layer.attached => layer.toImageSync(
      Offset.zero & size,
      pixelRatio: pixelRatio,
    ),
    _ => null,
  };
}

/// The places on the ground that the corners of a picture of the map lie on.
class _Ground {
  _Ground(this.size, VmapController map) {
    // The horizon has no place on the ground: from the highest line that has.
    for (final share in const [0.0, 0.2, 0.4, 0.6]) {
      final from = Rect.fromLTRB(
        0,
        size.height * share,
        size.width,
        size.height,
      );
      final on = [
        for (final corner in [
          from.topLeft,
          from.topRight,
          from.bottomRight,
          from.bottomLeft,
        ])
          ?map.toLatLng(corner),
      ];
      if (on.length < 4) continue;
      _from = from;
      _on = on;
      return;
    }
  }

  /// The size of the picture.
  final Size size;
  Rect _from = Rect.zero;
  List<LatLng> _on = const [];

  /// What lays the picture on the ground as [map] shows it now, or null
  /// where that cannot be told.
  Float64List? now(VmapController map) {
    final to = [for (final point in _on) ?map.toScreen(point)];
    return to.length < 4 ? null : onto(_from, to);
  }
}

class _Lying {
  _Lying(this.image, this.ground);

  final ui.Image image;
  final _Ground ground;

  void paint(Canvas canvas, VmapController map, double gone) {
    canvas.save();
    if (ground.now(map) case final matrix?) canvas.transform(matrix);
    canvas
      ..drawImageRect(
        image,
        Offset.zero & Size(image.width.toDouble(), image.height.toDouble()),
        Offset.zero & ground.size,
        Paint()
          ..filterQuality = FilterQuality.low
          ..color = Color.fromRGBO(0, 0, 0, 1 - gone),
      )
      ..restore();
  }
}

/// The projection that lays the corners of [from] on those of [to], both
/// clockwise from the top left.
@visibleForTesting
Float64List onto(Rect from, List<Offset> to) {
  final [p, q, r, s] = to;
  final sum = p - q + r - s;
  final a = q - r, b = s - r;
  final area = a.dx * b.dy - b.dx * a.dy;
  if (area == 0) return Matrix4.identity().storage;
  final g = (sum.dx * b.dy - b.dx * sum.dy) / area;
  final h = (a.dx * sum.dy - sum.dx * a.dy) / area;
  final across = q - p + q * g, down = s - p + s * h;
  final square = Matrix4(
    across.dx,
    across.dy,
    0,
    g, //
    down.dx,
    down.dy,
    0,
    h, //
    0,
    0,
    1,
    0, //
    p.dx,
    p.dy,
    0,
    1, //
  );
  return (square
        ..scaleByDouble(1 / from.width, 1 / from.height, 1, 1)
        ..translateByDouble(-from.left, -from.top, 0, 1))
      .storage;
}

class _DissolvePainter extends CustomPainter {
  _DissolvePainter(this.picture, this.map, this.gone)
    : super(repaint: Listenable.merge([map, gone]));

  final _Lying picture;
  final VmapController map;
  final Animation<double> gone;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    picture.paint(canvas, map, gone.value);
  }

  @override
  bool shouldRepaint(_DissolvePainter old) =>
      old.picture != picture || old.map != map;
}
