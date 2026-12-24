import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../engine.dart';
import '../render/frame_planes.dart';
import 'map_painter.dart';
import 'map_showing.dart';
import 'page_plane.dart';
import 'vmap_controller.dart';

/// The map in a browser: each frame's canvas pictures painted in turn
/// with the GPU's images in page elements between them, which the browser
/// lays over each other on the GPU, with no trip through Flutter's
/// renderer. Safari copies an image into Flutter's own WebGL context on
/// the CPU, about 50 ms for a frame the size of a window.
class PlanesView extends StatefulWidget {
  const PlanesView({
    required this.engine,
    required this.controller,
    required this.devicePixelRatio,
    required this.showing,
    required this.painted,
    required this.missed,
    super.key,
  });

  final VmapEngine engine;
  final VmapController controller;
  final double devicePixelRatio;

  /// How the page and Flutter's canvas show a frame together.
  final MapShowing showing;

  /// Told after each frame the map drew.
  final VoidCallback painted;

  /// Told after each frame the page could not show.
  final VoidCallback missed;

  @override
  State<PlanesView> createState() => _PlanesViewState();
}

class _PlanesViewState extends State<PlanesView> {
  final Map<int, PagePlane> _pages = {};
  late final _planes = FramePlanes()
    ..takes = _takes
    ..onHand = (index, plane) => showPlane(
      _pages,
      index,
      plane,
      held: widget.showing == MapShowing.pageWithCanvas,
    );

  /// The pictures of the frame the page shows.
  List<ui.Picture> _pictures = const [];

  /// How many images the frame drawn now has, when the page has too few
  /// elements for them. It keeps the last frame then, whole.
  int? _refused;

  bool _takes(int images) {
    if (_pictures.isEmpty || images <= _pages.length) return true;
    _refused = images;
    return false;
  }

  /// Whether the last frame had an image whose page element was not there
  /// yet. It is drawn again once the element is, and only then counts.
  bool _missed = false;
  final ValueNotifier<int> _again = ValueNotifier(0);

  void _made(int index, PagePlane page) {
    _pages[index] = page;
    SchedulerBinding.instance
      ..addPostFrameCallback((_) {
        if (mounted) _again.value++;
      })
      ..scheduleFrame();
  }

  @override
  void dispose() {
    _again.dispose();
    super.dispose();
  }

  /// GPU planes the last frame had, which the stack has a place for. A
  /// frame has one nearly always, so its place is there from the start.
  int _places = 1;

  /// Whether a frame goes into Flutter's own picture for now: where that
  /// picture reaches the page late, a map moved here from the canvas keeps
  /// showing there until its page elements exist, with no empty frame in
  /// between.
  bool get _onCanvasMeanwhile =>
      widget.showing.canvasTrails && _pages.length < _places;

  void _drawn() {
    final gpu = _planes.gpu;
    final refused = _refused;
    _refused = null;
    if (refused == null) {
      _pictures = [..._planes.pictures];
      for (var i = gpu.length; i < _places; i++) {
        _planes.onHand!(i, const GpuPlane([]));
      }
    }
    final places = refused ?? gpu.length;
    if (places != _places) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        setState(() => _places = places);
        _pages.removeWhere((i, _) => i >= places);
      });
    }
    _missed =
        refused != null ||
        gpu.indexed.any((plane) => !_pages.containsKey(plane.$1));
    _missed ? widget.missed() : widget.painted();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: Stack(
      fit: StackFit.expand,
      children: [
        CustomPaint(
          painter: _FramePainter(
            MapPainter(
              widget.engine,
              widget.controller,
              widget.devicePixelRatio,
              widget.painted,
            ),
            _planes,
            _drawn,
            () => _pictures,
            () => _onCanvasMeanwhile,
            _again,
          ),
        ),
        for (var i = 0; i < _places; i++) ...[
          IgnorePointer(
            key: ValueKey(('gpu', i)),
            child: pagePlaneView((page) => _made(i, page)),
          ),
          CustomPaint(
            key: ValueKey(('picture', i)),
            painter: _PicturePainter(() => _pictures, i + 1),
          ),
        ],
      ],
    ),
  );
}

/// Draws the frame into the planes and paints the first picture.
class _FramePainter extends CustomPainter {
  _FramePainter(
    this.whole,
    this.planes,
    this.drawn,
    this.pictures,
    this.onCanvas,
    Listenable again,
  ) : super(repaint: Listenable.merge([whole.engine, whole.controller, again]));

  /// Paints the frame when it goes on Flutter's canvas, as [onCanvas] says.
  final MapPainter whole;
  final FramePlanes planes;
  final VoidCallback drawn;
  final List<ui.Picture> Function() pictures;
  final bool Function() onCanvas;

  @override
  void paint(Canvas canvas, Size size) {
    if (onCanvas()) return whole.paint(canvas, size);
    whole.engine.paintPlanes(
      planes,
      size,
      whole.controller.camera,
      devicePixelRatio: whole.devicePixelRatio,
      ahead: whole.controller.destination,
    );
    drawn();
    canvas
      ..clipRect(Offset.zero & size)
      ..drawPicture(pictures().first);
  }

  @override
  bool shouldRepaint(_FramePainter old) => whole.shouldRepaint(old.whole);
}

/// Paints the frame's picture [index], over the GPU's images before it.
class _PicturePainter extends CustomPainter {
  _PicturePainter(this.pictures, this.index);

  final List<ui.Picture> Function() pictures;
  final int index;

  @override
  void paint(Canvas canvas, Size size) {
    final all = pictures();
    if (index >= all.length) return;
    canvas
      ..clipRect(Offset.zero & size)
      ..drawPicture(all[index]);
  }

  @override
  bool shouldRepaint(_PicturePainter old) => true;
}
