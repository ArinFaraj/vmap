import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';
import 'dart:ui_web' as ui_web;

import 'package:flutter/foundation.dart' show kIsWasm;
import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

import '../gpu/gpu_shim/shared/page_image.dart';
import '../render/frame_planes.dart';
import 'map_showing.dart';
import 'page_still.dart';

/// Whether Flutter draws a frame on the page at once, as the map's page
/// elements are shown: in Safari and Firefox, where copying an image into
/// Flutter's own WebGL context also goes through the CPU, and wherever
/// Flutter draws on the page's own thread. It has another thread only in an
/// app compiled to WebAssembly on a cross-origin isolated page, and shows its
/// frame a frame or more later from there.
bool get _canvasAtOnce =>
    !kIsWasm ||
    !web.window.crossOriginIsolated ||
    switch (ui_web.browser.browserEngine) {
      ui_web.BrowserEngine.webkit || ui_web.BrowserEngine.firefox => true,
      _ => false,
    };

/// Where the map's frames are shown. Page elements cost no trip through
/// Flutter's renderer, so GPU images go there wherever the canvas keeps
/// up with them. Where Flutter's own frame trails the page, a map with
/// anything that moves on the canvas ([mapOnCanvas]) stays on the canvas
/// whole, since what the canvas paints would lag the rest by a frame, and
/// one under widgets ([widgetsOverMap]) has its images wait for the canvas.
MapShowing mapShowing({
  required bool mapOnCanvas,
  required bool widgetsOverMap,
}) {
  if (_canvasAtOnce) return MapShowing.page;
  if (mapOnCanvas) return MapShowing.canvas;
  return widgetsOverMap ? MapShowing.pageWithCanvas : MapShowing.pageAhead;
}

/// The time on the clock Flutter's frame timings are told by.
double pageMicros() => web.window.performance.now() * 1000;

/// A page element showing GPU images laid over each other: a canvas for
/// each, which takes its image without a copy.
abstract interface class PagePlane {}

class _Plane implements PagePlane {
  _Plane(this._under, this.element);

  /// What the page fills under the images, a child for each fill.
  final web.HTMLElement _under;
  final web.HTMLElement element;
  List<String> _fills = const [];

  /// Fills the page under the images, setting only what changed.
  void _fillUnder(List<PlainFill> fills) {
    final styles = [for (final fill in fills) _styleOf(fill)];
    for (var i = 0; i < styles.length || i < _fills.length; i++) {
      final style = i < styles.length ? styles[i] : 'display:none';
      if (i < _fills.length && _fills[i] == style) continue;
      while (_under.children.length <= i) {
        _under.append(web.HTMLDivElement());
      }
      _under.children.item(i)!.setAttribute('style', style);
    }
    _fills = styles;
  }

  static String _styleOf(PlainFill fill) {
    String css(Color c) =>
        'rgba(${(c.r * 255).round()},${(c.g * 255).round()},'
        '${(c.b * 255).round()},${c.a})';
    final PlainFill(:top, :bottom, :colors, :stops) = fill;
    final look = stops == null
        ? css(colors.single)
        : 'linear-gradient(${[for (final (i, c) in colors.indexed) '${css(c)} ${stops[i] * 100}%'].join(',')})';
    return 'position:absolute;left:0;right:0;top:${top}px;'
        'height:${bottom - top}px;background:$look';
  }

  final List<(web.HTMLCanvasElement, web.ImageBitmapRenderingContext)>
  _canvases = [];

  /// Planes waiting for the frame after the one they were handed in, each
  /// with the time it was handed.
  final List<(GpuPlane, double)> _held = [];
  bool _asked = false;

  /// The backend's own canvas, while this plane shows a frame left in it.
  web.HTMLCanvasElement? _own;

  /// The frame shown in [_own].
  PageCanvas? _left;

  /// Shows [bitmap] in place [index] in the stead of the frame left in the
  /// backend's canvas, which it is a copy of.
  void _taken(int index, Object bitmap) {
    final (canvas, context) = _canvases[index];
    context.transferFromImageBitmap(bitmap as web.ImageBitmap);
    canvas.style.display = 'block';
    _own?.style.display = 'none';
    _own = _left = null;
    _last[index] = canvas;
  }

  /// What each place showed last, for an image kept there.
  final List<web.HTMLCanvasElement?> _last = [];

  /// Shows [plane] in the browser's next frame, when Flutter's own frame
  /// drawn with it has reached the page too, so widgets laid over the map
  /// stay on it.
  void showWithCanvas(GpuPlane plane) {
    _held.add((plane, web.window.performance.now()));
    _ask();
  }

  void _ask() {
    if (_asked) return;
    _asked = true;
    web.window.requestAnimationFrame(
      ((JSNumber time) {
        _asked = false;
        _showDue(time.toDartDouble);
      }).toJS,
    );
  }

  /// Shows the planes handed before the frame that began at [time], in
  /// order, so each one's images are where the next keeps them from; the
  /// browser paints only the last. One handed in this frame, by a callback
  /// that ran first, waits.
  void _showDue(double time) {
    while (_held.isNotEmpty && _held.first.$2 < time) {
      show(_held.removeAt(0).$1);
    }
    if (_held.isNotEmpty) _ask();
  }

  void show(GpuPlane plane) {
    _fillUnder(plane.under);
    final images = plane.images;
    while (_canvases.length < images.length) {
      final canvas = web.HTMLCanvasElement();
      _fill(canvas);
      element.append(canvas);
      _canvases.add((
        canvas,
        canvas.getContext('bitmaprenderer')! as web.ImageBitmapRenderingContext,
      ));
    }
    web.HTMLCanvasElement? shown;
    if (!images.any((image) => image is PageKept)) {
      _left?.onTaken = null;
      _left = null;
    }
    for (var i = 0; i < _canvases.length; i++) {
      final (canvas, context) = _canvases[i];
      canvas.style.display = 'none';
      if (i >= images.length) continue;
      final image = images[i];
      final web.HTMLCanvasElement showing;
      switch (image) {
        case PageBitmap(:final source):
          context.transferFromImageBitmap(source as web.ImageBitmap);
          showing = canvas;
        case PageCanvas(:final source):
          showing = shown = source as web.HTMLCanvasElement;
          _left = image..onTaken = (bitmap) => _taken(i, bitmap);
          if (!element.isSameNode(showing.parentNode)) {
            _fill(showing);
            element.append(showing);
          }
        case PageKept():
          final last = i < _last.length ? _last[i] : null;
          if (last == null) continue;
          showing = last;
          if (!identical(last, canvas)) shown = last;
      }
      while (_last.length <= i) {
        _last.add(null);
      }
      _last[i] = showing;
      showing.style.display = 'block';
    }
    final own = _own;
    if (own != null && shown == null && element.isSameNode(own.parentNode)) {
      own.style.display = 'none';
    }
    _own = shown;
    final warp = plane.warp;
    element.style.transform = warp == null ? '' : _css(warp);
    final clip = plane.clip;
    element.style.clipPath = clip == null
        ? ''
        : 'polygon(${[for (final p in clip) '${p.dx}px ${p.dy}px'].join(',')})';
  }

  /// [warp] as a CSS transform. Firefox drops a WebGL canvas from the
  /// frame in which a transform is set on it, so there a frame shown again
  /// stays where it was drawn.
  static String _css(Float64List warp) =>
      ui_web.browser.browserEngine == ui_web.BrowserEngine.firefox
      ? ''
      : 'matrix3d(${warp.join(',')})';

  static void _fill(web.HTMLElement element) => element.style
    ..position = 'absolute'
    ..left = '0'
    ..top = '0'
    ..width = '100%'
    ..height = '100%'
    ..pointerEvents = 'none';
}

class _Still implements PageStill {
  _Still(this._canvas);

  final web.HTMLCanvasElement _canvas;
  Timer? _gone;

  @override
  void move(Float64List matrix) =>
      _canvas.style.transform = 'matrix3d(${matrix.join(',')})';

  @override
  void dissolve(Duration time) {
    _canvas.style
      ..transition = 'opacity ${time.inMilliseconds}ms ease-in-out'
      ..opacity = '0';
    _gone ??= Timer(time, remove);
  }

  @override
  void remove() {
    _gone?.cancel();
    _canvas.remove();
  }
}

/// The picture that [pages] show with [under] behind it, over them, or null
/// while they show none. Only Chromium is known to let it be copied: in Safari
/// and Firefox the frame stands in the canvas WebGL drew it in.
PageStill? stillOf(Map<int, PagePlane> pages, Color? under) {
  if (ui_web.browser.browserEngine != ui_web.BrowserEngine.blink) return null;
  final planes = [
    for (final index in pages.keys.toList()..sort()) pages[index]! as _Plane,
  ];
  final shown = [
    for (final plane in planes)
      for (final canvas in plane._last.nonNulls)
        if (canvas.style.display != 'none' && canvas.width > 0) canvas,
  ];
  if (shown.isEmpty) return null;
  final still = web.HTMLCanvasElement()
    ..width = shown.first.width
    ..height = shown.first.height;
  final context = still.getContext('2d') as web.CanvasRenderingContext2D?;
  if (context == null) return null;
  if (under != null) {
    int part(double of) => (of * 255).round();
    context
      ..fillStyle =
          'rgba(${part(under.r)},${part(under.g)},${part(under.b)},${under.a})'
              .toJS
      ..fillRect(0, 0, still.width, still.height);
  }
  for (final canvas in shown) {
    context.drawImage(canvas, 0, 0, still.width, still.height);
  }
  _Plane._fill(still);
  still.style
    ..transformOrigin = '0 0'
    ..zIndex = '1';
  planes.last.element.append(still);
  return _Still(still);
}

void _letGo(GpuPlane plane) {
  for (final image in plane.images) {
    if (image case PageBitmap(:final source)) {
      (source as web.ImageBitmap).close();
    }
  }
}

/// Shows [plane] in its element in [pages], or lets go of its images
/// when it has none yet. With [held] it waits for the browser's next
/// frame, which Flutter's own frame drawn with it reaches too.
void showPlane(
  Map<int, PagePlane> pages,
  int index,
  GpuPlane plane, {
  required bool held,
}) {
  final page = pages[index] as _Plane?;
  if (page == null) return _letGo(plane);
  held ? page.showWithCanvas(plane) : page.show(plane);
}

/// A page element for GPU images, handed to [onCreated] once it exists.
Widget pagePlaneView(void Function(PagePlane plane) onCreated) =>
    HtmlElementView.fromTagName(
      tagName: 'div',
      onElementCreated: (Object element) {
        final outer = element as web.HTMLElement;
        outer.style
          ..position = 'relative'
          ..overflow = 'hidden'
          ..width = '100%'
          ..height = '100%'
          ..pointerEvents = 'none';
        final under = web.HTMLDivElement(), images = web.HTMLDivElement();
        _Plane._fill(under);
        _Plane._fill(images);
        images.style.transformOrigin = '0 0';
        outer
          ..append(under)
          ..append(images);
        onCreated(_Plane(under, images));
      },
    );
