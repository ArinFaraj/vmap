import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../engine.dart';
import '../render/frame_planes.dart';
import '../render/page_frames.dart';
import 'map_painter.dart';
import 'map_showing.dart';
import 'page_plane.dart';
import 'page_still.dart';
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
    required this.alone,
    required this.painted,
    required this.missed,
    super.key,
  });

  final VmapEngine engine;
  final VmapController controller;
  final double devicePixelRatio;

  /// How the page and Flutter's canvas show a frame together.
  final MapShowing showing;

  /// Whether nothing else follows the map frame by frame. Such a map draws
  /// in the page between Flutter's frames, which draw all of the app's
  /// canvases again, for as long as its own pictures on them stay the same.
  final bool alone;

  /// Told after each frame the map drew.
  final VoidCallback painted;

  /// Told after each frame the page's elements could not show.
  final VoidCallback missed;

  @override
  State<PlanesView> createState() => _PlanesViewState();
}

class _PlanesViewState extends State<PlanesView> implements ShowsInPage {
  @override
  PageStill? still() => _onCanvas || _whole
      ? null
      : stillOf(_pages, widget.engine.backgroundColor);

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
    if (_unseen) return false;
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

  /// Whether the last frame's pictures are the ones Flutter's canvases show.
  bool _still = false;

  /// Whether [_pictures] are those of the last frame drawn.
  bool _keptLast = false;

  /// Whether the frame drawn last came between Flutter's, and its pictures
  /// are for Flutter's next one to paint.
  bool _painted = false;

  /// Whether the map changed since it was drawn, and a frame of the page is
  /// to draw it.
  bool _stale = false;
  Size _size = Size.zero;
  final GlobalKey _boundary = GlobalKey();

  bool get _goesAlone =>
      pageFrames != null &&
      widget.alone &&
      _still &&
      _shown &&
      !_onCanvas &&
      !_missed &&
      _shows;

  /// Whether Flutter shows the map.
  bool get _shows {
    final on = _boundary.currentContext?.findRenderObject();
    return on is _RenderShown && on.shows;
  }

  void _changed() {
    _stale = true;
    if (!_goesAlone) return _paintWithFlutter();
    switch (SchedulerBinding.instance.schedulerPhase) {
      case SchedulerPhase.idle || SchedulerPhase.postFrameCallbacks:
        pageFrames!.paint(_drawAlone);
      case _:
        // Moved by one of Flutter's frames, it is drawn at the end of it.
        SchedulerBinding.instance.addPostFrameCallback((_) => _drawAlone());
    }
  }

  void _paintWithFlutter() {
    widget.engine.frames.onPage = false;
    _again.value++;
  }

  void _drawAlone() {
    if (!mounted || !_stale) return;
    if (!_goesAlone) return _paintWithFlutter();
    _draw(_size);
    if (_whole) return _paintWithFlutter();
    if (_still) return;
    _painted = true;
    _paintWithFlutter();
  }

  /// Draws the frame into the page's elements.
  void _draw(Size size) {
    _stale = false;
    _planes
      ..waits = widget.showing == MapShowing.pageWithCanvas
      ..fillsUnder = _shown && !_onCanvas && _pages.containsKey(0);
    widget.engine.paintPlanes(
      _planes,
      size,
      widget.controller.camera,
      devicePixelRatio: widget.devicePixelRatio,
      ahead: widget.controller.destination,
    );
    _drawn();
    widget.engine.frames.onPage = _goesAlone;
  }

  /// Draws the frame as Flutter paints, unless it was drawn already.
  void _drawPainting(Size size) {
    final painted = _painted && !_stale && size == _size;
    _painted = false;
    _size = size;
    if (!painted) _draw(size);
  }

  void _drawAgain() => SchedulerBinding.instance
    ..addPostFrameCallback((_) {
      if (mounted) _paintWithFlutter();
    })
    ..scheduleFrame();

  void _listen(PlanesView to) {
    to.engine.addListener(_changed);
    to.controller.addListener(_changed);
  }

  void _unlisten(PlanesView to) {
    to.engine
      ..removeListener(_changed)
      ..frames.onPage = false;
    to.controller.removeListener(_changed);
  }

  @override
  void initState() {
    super.initState();
    _unseen = !widget.engine.styleLoaded;
    _listen(widget);
    if (_trails) _await();
  }

  @override
  void didUpdateWidget(PlanesView old) {
    super.didUpdateWidget(old);
    if (old.engine != widget.engine || old.controller != widget.controller) {
      _unlisten(old);
      _listen(widget);
    }
    // Until the canvas with the whole map is there, the page keeps showing
    // the frame under it.
    if (widget.showing == MapShowing.canvas && old.showing != widget.showing) {
      _await();
    }
  }

  @override
  void dispose() {
    _unlisten(widget);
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

  /// How long to wait for word of it. The map shows right meanwhile. Let go
  /// early it is empty, or shows and then goes under the cover Flutter drew
  /// before it, which a slow device may take many seconds over.
  int get _patienceMicros =>
      widget.showing == MapShowing.canvas ? 10000000 : 60000000;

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

  /// Whether the map opened with nothing loaded and no frame of it has been
  /// shown. Until the page's elements are there it draws unseen, over its
  /// background: a frame laid on Flutter's canvas for that moment would
  /// leave a copy the size of the screen in Flutter's memory.
  late bool _unseen;

  /// Draws the frame if the map changed since the last one: drawn for each of
  /// the frames it waits through, it would hold up the one it waits for.
  void _drawUnseen(Size size) {
    if (_stale || size != _size) {
      _size = size;
      _draw(size);
    }
    _whole = false;
    _wait();
  }

  /// Whether this frame's map goes on the last picture.
  bool _whole = false;

  /// Whether a page element has shown a frame. Until then a frame drawn
  /// whole goes on the first picture, under the empty elements: above them
  /// Flutter would need a canvas of its own, and keep it.
  bool _shown = false;

  void _drawWhole() {
    _whole = true;
    _still = _keptLast = false;
    _wait();
  }

  /// Has Flutter send frames until its canvases have caught up, or for as
  /// long as it has patience: it tells of a frame only as later ones are
  /// drawn. The map is not painted again for them, which would hold them up.
  void _wait() {
    if (_waiting || _since == null) return;
    _waiting = true;
    SchedulerBinding.instance
      ..addPostFrameCallback((_) {
        _waiting = false;
        final since = _since;
        if (!mounted || since == null) return;
        if (pageMicros() - since > _patienceMicros) return _caughtUp();
        if (_shows) _wait();
      })
      ..scheduleFrame();
  }

  bool _waiting = false;

  void _drawn() {
    final gpu = _planes.gpu;
    final refused = _refused;
    _refused = null;
    if (refused != null) _still = false;
    _whole = refused != null && _trails;
    if (refused == null) {
      _still = _keptLast && _planes.same;
      if (_still && _pictures.length == _planes.pictures.length) {
        for (final picture in _planes.pictures) {
          picture.dispose();
        }
      } else {
        _pictures = [..._planes.pictures];
      }
      for (var i = gpu.length; i < _places; i++) {
        _planes.onHand!(i, const GpuPlane([]));
      }
      if (gpu.isNotEmpty) _shown = true;
    }
    _keptLast = refused == null;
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

  /// A frame on a canvas that has not reached the page yet counts once it is
  /// drawn again after that.
  void _paintedWhole() => _since != null && widget.showing.canvasTrails
      ? widget.missed()
      : widget.painted();

  late MapPainter _map;

  @override
  Widget build(BuildContext context) {
    _map = MapPainter(
      widget.engine,
      widget.controller,
      widget.devicePixelRatio,
      _paintedWhole,
    );
    return _Shown(
      key: _boundary,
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

/// A repaint boundary that knows whether Flutter shows it: it does not under
/// another page of the app.
class _Shown extends SingleChildRenderObjectWidget {
  const _Shown({super.key, super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderShown();
}

class _RenderShown extends RenderRepaintBoundary {
  bool get shows => layer?.attached ?? false;
}

/// Draws the frame into the planes and paints the first picture.
class _FramePainter extends CustomPainter {
  _FramePainter(this.state, this.whole) : super(repaint: state._again);

  final _PlanesViewState state;

  /// Paints the frame when it goes on Flutter's canvas.
  final MapPainter whole;

  @override
  void paint(Canvas canvas, Size size) {
    if (!state._onCanvas) {
      state
        .._unseen = false
        .._drawPainting(size);
    } else if (state._unseen && state.widget.showing != MapShowing.canvas) {
      state._drawUnseen(size);
    } else {
      state
        .._unseen = false
        .._drawWhole();
    }
    canvas
      ..clipRect(Offset.zero & size)
      // Something is always drawn here, or Flutter would do without this
      // canvas in one frame and add it in another.
      ..drawRect(Offset.zero & size, Paint()..color = const Color(0x00000000));
    if (state._unseen) {
      if (state.widget.engine.backgroundColor case final color?) {
        canvas.drawRect(Offset.zero & size, Paint()..color = color);
      }
    } else if (state._whole && !state._shown) {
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
