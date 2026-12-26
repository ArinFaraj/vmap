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

  /// Told after each frame the page's elements could not show.
  final VoidCallback missed;

  @override
  State<PlanesView> createState() => _PlanesViewState();
}

class _PlanesViewState extends State<PlanesView> {
  final Map<int, PagePlane> _pages = {};
  late final _planes = FramePlanes()
    ..takes = _takes
    ..onHand = (index, plane) => _showPlane(index, plane);

  void _showPlane(int index, GpuPlane plane) => showPlane(
    _pages,
    index,
    plane,
    held: widget.showing == MapShowing.pageWithCanvas,
  );

  /// The pictures of the frame the page shows.
  List<ui.Picture> _pictures = const [];

  /// How many images the frame drawn now has, when the page has too few
  /// elements for them.
  int? _refused;

  bool _takes(int images) {
    if (!_trails && _pictures.isEmpty || images <= _pages.length) return true;
    _refused = images;
    return false;
  }

  /// Whether the last frame had an image whose page element was not there
  /// yet. It is drawn again once the element is, and only then counts.
  bool _missed = false;
  final ValueNotifier<int> _again = ValueNotifier(0);

  void _made(int index, PagePlane page) {
    _pages[index] = page;
    if (_trails) _await();
    _drawAgain();
  }

  void _drawAgain() => SchedulerBinding.instance
    ..addPostFrameCallback((_) {
      if (mounted) _again.value++;
    })
    ..scheduleFrame();

  @override
  void initState() {
    super.initState();
    if (_trails) _await();
  }

  @override
  void didUpdateWidget(PlanesView old) {
    super.didUpdateWidget(old);
    // Until the canvas with the whole map is there, the page keeps showing
    // the frame under it.
    if (widget.showing == MapShowing.canvas && old.showing != widget.showing) {
      _await();
    }
  }

  @override
  void dispose() {
    if (_since != null) {
      SchedulerBinding.instance.removeTimingsCallback(_reached);
    }
    _again.dispose();
    super.dispose();
  }

  /// GPU planes the last frame had, which the stack has a place for. A
  /// frame has one nearly always, so its place is there from the start.
  ///
  /// Flutter changes the page's elements at once and fills its own canvases
  /// a frame or more later, when it draws on another thread. A place that
  /// comes or goes leaves the canvas over it, with the widgets drawn there,
  /// empty until then. So where the canvas trails the page the places stay
  /// as they are, and a frame that needs more goes on the canvas whole.
  int _places = 1;

  bool get _trails =>
      widget.showing == MapShowing.canvas || widget.showing.canvasTrails;

  /// The time from which a frame of Flutter's has the page as it is laid
  /// out now, while none has reached it.
  double? _since;
  static const _patienceMicros = 1000000;

  /// Waits for Flutter's canvases to catch up with the page's elements.
  void _await() {
    if (_since == null) {
      SchedulerBinding.instance.addTimingsCallback(_reached);
    }
    _since = pageMicros();
  }

  void _reached(List<ui.FrameTiming> frames) {
    final since = _since;
    if (since == null) return;
    if (frames.any(
      (f) => f.timestampInMicroseconds(ui.FramePhase.buildStart) >= since,
    )) {
      _caughtUp();
    }
  }

  void _caughtUp() {
    _since = null;
    SchedulerBinding.instance.removeTimingsCallback(_reached);
    if (widget.showing != MapShowing.canvas) return _drawAgain();
    // The canvas covers these now, and shows through where the map does.
    _pictures = const [];
    for (final index in _pages.keys) {
      _showPlane(index, const GpuPlane([]));
    }
  }

  /// Whether a frame is drawn whole on Flutter's canvas over the page's
  /// elements: as the map asks for, and until the elements it needs are
  /// there with the canvases around them.
  bool get _onCanvas =>
      widget.showing == MapShowing.canvas ||
      _trails && (_since != null || _pages.length < _places);

  /// Whether this frame's map goes on the last picture.
  bool _whole = false;

  /// Whether a page element has shown a frame. Until then a frame drawn
  /// whole goes on the first picture, under the empty elements: above them
  /// Flutter would need a canvas of its own, and keep it.
  bool _shown = false;

  void _drawWhole() {
    _whole = true;
    final since = _since;
    if (since == null) return;
    if (pageMicros() - since > _patienceMicros) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted && _since != null) _caughtUp();
      });
    } else {
      // Flutter tells of its frames only as later ones are drawn.
      _drawAgain();
    }
  }

  void _drawn() {
    final gpu = _planes.gpu;
    final refused = _refused;
    _refused = null;
    _whole = refused != null && _trails;
    if (refused == null) {
      _pictures = [..._planes.pictures];
      for (var i = gpu.length; i < _places; i++) {
        _planes.onHand!(i, const GpuPlane([]));
      }
      if (gpu.isNotEmpty) _shown = true;
    }
    final places = refused ?? gpu.length;
    if (!_trails && places != _places) {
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

  late MapPainter _map;

  @override
  Widget build(BuildContext context) {
    _map = MapPainter(
      widget.engine,
      widget.controller,
      widget.devicePixelRatio,
      widget.painted,
    );
    return RepaintBoundary(
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(painter: _FramePainter(this, _map)),
          for (var i = 0; i < _places; i++) ...[
            IgnorePointer(
              key: ValueKey(('gpu', i)),
              child: pagePlaneView((page) => _made(i, page)),
            ),
            CustomPaint(
              key: ValueKey(('picture', i)),
              painter: _PicturePainter(this, i + 1),
            ),
          ],
        ],
      ),
    );
  }
}

/// Draws the frame into the planes and paints the first picture.
class _FramePainter extends CustomPainter {
  _FramePainter(this.state, this.whole)
    : super(
        repaint: Listenable.merge([
          whole.engine,
          whole.controller,
          state._again,
        ]),
      );

  final _PlanesViewState state;

  /// Paints the frame when it goes on Flutter's canvas.
  final MapPainter whole;

  @override
  void paint(Canvas canvas, Size size) {
    if (state._onCanvas) {
      state._drawWhole();
    } else {
      whole.engine.paintPlanes(
        state._planes,
        size,
        whole.controller.camera,
        devicePixelRatio: whole.devicePixelRatio,
        ahead: whole.controller.destination,
      );
      state._drawn();
    }
    canvas
      ..clipRect(Offset.zero & size)
      // Something is always drawn here, or Flutter would do without this
      // canvas in one frame and add it in another.
      ..drawRect(Offset.zero & size, Paint()..color = const Color(0x00000000));
    if (state._whole && !state._shown) {
      state._map.paint(canvas, size);
    } else if (state._pictures.firstOrNull case final first?) {
      canvas.drawPicture(first);
    }
  }

  @override
  bool shouldRepaint(_FramePainter old) => whole.shouldRepaint(old.whole);
}

/// Paints the frame's picture [index], over the GPU's images before it, and
/// on the last a frame drawn whole.
class _PicturePainter extends CustomPainter {
  _PicturePainter(this.state, this.index);

  final _PlanesViewState state;
  final int index;

  @override
  void paint(Canvas canvas, Size size) {
    if (state._whole) {
      if (state._shown && index == state._places) {
        state._map.paint(canvas, size);
      }
      return;
    }
    final all = state._pictures;
    if (index >= all.length) return;
    canvas
      ..clipRect(Offset.zero & size)
      ..drawPicture(all[index]);
  }

  @override
  bool shouldRepaint(_PicturePainter old) => true;
}
