part of '_webgl.dart';

/// An `OffscreenCanvas` or an `HTMLCanvasElement`: the members both have.
extension type _Canvas._(JSObject _) implements JSObject {
  external int width;
  external int height;
  external JSObject? getContext(String contextId, [JSAny? options]);
}

/// The canvas the context draws in, and how a frame in it reaches the page.
///
/// A page element shows a frame left in it with no copy, and needs no second
/// buffer of the screen's size. A frame that is to wait for Flutter's own
/// leaves as a bitmap: `transferToImageBitmap` hands the canvas of Chromium
/// over without a copy when it is off the page, so there a map under widgets
/// draws in one. The same call costs Firefox 6 to 26 ms a frame and Safari
/// 1.6, which show Flutter's frame at once and never wait.
sealed class _Presenter {
  factory _Presenter() {
    if (ui_web.browser.browserEngine != ui_web.BrowserEngine.blink) {
      return _ElementPresenter();
    }
    return pageFramesWait ? _OffscreenPresenter() : _PagePresenter();
  }

  _Presenter._();

  _Canvas get canvas;

  /// Whether frames are drawn in the canvas itself, which then has depth
  /// and stencil of its own.
  bool get framesInCanvas => false;

  /// Claims the canvas for the frame a pass into [target] draws, when it
  /// can be drawn there.
  void claimFor(WebGlContext context, RenderTarget target) {}

  /// Whether [texture]'s frame is in the canvas and not in the texture,
  /// which is where a pass into it draws.
  bool holds(Texture texture) => false;

  /// Copies the frame in the canvas into its own texture, for anything
  /// that reads it there or needs the canvas: with [only], that texture's
  /// frame and no other.
  void spill(WebGlContext context, {Texture? only}) {}

  /// [texture] as an `ImageBitmap`, taken from the canvas.
  web.ImageBitmap bitmapOf(WebGlContext context, Texture texture);

  /// A frame of [shower] in [texture] for the page to show, [whole] when
  /// it is all of the frame.
  PageImage frame(
    WebGlContext context,
    Texture texture,
    Object shower, {
    required bool whole,
  }) => PageBitmap(bitmapOf(context, texture));

  /// Whether a frame stays in the canvas once the page has shown it.
  bool get preserves => false;

  /// [shower] is about to draw a frame, to be shown at once and [whole] in
  /// one image, or not.
  void begin(WebGlContext context, Object shower, {required bool whole}) {}

  /// [shower] shows no more frames.
  void forget(Object shower) {}
}

/// A canvas a frame drawn whole from a clear and shown once is drawn in
/// itself: the copy from a texture into the canvas is saved.
sealed class _FramePresenter extends _Presenter {
  _FramePresenter() : super._();

  /// The frame whose pixels are in the canvas and not in its own texture,
  /// and the depth texture the canvas's depth and stencil stand for.
  WebGlTexture? _held;
  Texture? _heldDepth;

  /// The textures given a frame of the canvas to hold, each until no frame
  /// has gone to one for [_lingers]: a map that draws its frames in the
  /// canvas needs them for its first ones only. A frame is shown in the
  /// turn that draws it, so nothing is lost.
  final Set<Texture> _spilled = {};
  final Stopwatch _spilledAt = Stopwatch();
  Timer? _letGo;
  static const _lingers = Duration(seconds: 1);

  void _emptySpilled(WebGlContext context) {
    final left = _lingers - _spilledAt.elapsed;
    if (left > Duration.zero) {
      _letGo = Zone.root.createTimer(left, () => _emptySpilled(context));
      return;
    }
    _letGo = null;
    context._emptyTextures(_spilled);
    _spilled.clear();
  }

  @override
  bool get framesInCanvas => true;

  @override
  bool holds(Texture texture) => identical(_held, texture);

  /// A frame is drawn in the canvas, with the canvas's own depth and
  /// stencil, when it begins from a clear. A pass the canvas cannot take
  /// sends the frame it draws back to its texture.
  @override
  void claimFor(WebGlContext context, RenderTarget target) {
    final color = target.colorAttachments.first;
    final texture = color.texture.webGl;
    final depth = target.depthStencilAttachment?.texture;
    if (!_fits(target)) {
      spill(context, only: texture);
    } else if (identical(_held, texture)) {
      if (depth != null) _heldDepth = depth;
    } else if (color.loadAction == LoadAction.clear) {
      spill(context);
      _held = texture;
      _heldDepth = depth;
      if (canvas.width != texture.width) canvas.width = texture.width;
      if (canvas.height != texture.height) canvas.height = texture.height;
    }
  }

  /// Whether the canvas can stand for [target]: one frame shown once, with
  /// the canvas's format and depth.
  static bool _fits(RenderTarget target) {
    if (target.colorAttachments.length != 1) return false;
    final color = target.colorAttachments.first;
    final texture = color.texture.webGl;
    final depth = target.depthStencilAttachment?.texture;
    return texture._showsOnce &&
        texture.sampleCount == 1 &&
        texture.format == PixelFormat.r8g8b8a8UNormInt &&
        color.mipLevel == 0 &&
        color.slice == 0 &&
        (depth == null ||
            (depth.format == PixelFormat.d24UnormS8Uint &&
                depth.sampleCount == 1 &&
                depth.width == texture.width &&
                depth.height == texture.height));
  }

  /// The copy a frame drawn in its texture costs when it is shown.
  @override
  void spill(WebGlContext context, {Texture? only}) {
    final held = _held;
    if (held == null || (only != null && !identical(held, only))) return;
    // The pass being recorded may draw in the canvas, so it is issued
    // while the canvas still holds its frame.
    context._leavePass();
    final depth = _heldDepth;
    _held = null;
    _heldDepth = null;
    _spilled
      ..add(held)
      ..addAll([?depth]);
    _spilledAt
      ..reset()
      ..start();
    _letGo ??= Zone.root.createTimer(_lingers, () => _emptySpilled(context));
    final gl = context._gl;
    final fbo = context._framebufferFor(held, 0, 0, depth);
    context._state.disable(web.WebGL2RenderingContext.SCISSOR_TEST);
    gl.bindFramebuffer(web.WebGL2RenderingContext.READ_FRAMEBUFFER, null);
    gl.bindFramebuffer(web.WebGL2RenderingContext.DRAW_FRAMEBUFFER, fbo);
    // The canvas holds the frame upright and its texture top-down. Depth
    // and stencil go in a blit of their own, which a canvas whose depth
    // format differs refuses without losing the colour.
    for (final mask in [
      web.WebGL2RenderingContext.COLOR_BUFFER_BIT,
      if (depth != null)
        web.WebGL2RenderingContext.DEPTH_BUFFER_BIT |
            web.WebGL2RenderingContext.STENCIL_BUFFER_BIT,
    ]) {
      gl.blitFramebuffer(
        0,
        0,
        held.width,
        held.height,
        0,
        held.height,
        held.width,
        0,
        mask,
        web.WebGL2RenderingContext.NEAREST,
      );
    }
    gl.bindFramebuffer(web.WebGL2RenderingContext.FRAMEBUFFER, null);
  }

  /// Leaves [texture]'s frame in the canvas for the browser to take.
  void _finish(WebGlContext context, Texture texture) {
    if (!holds(texture)) return context._blitTextureToCanvas(texture);
    context._leavePass();
    _held = null;
    _heldDepth = null;
    context._gl
      ..bindFramebuffer(web.WebGL2RenderingContext.FRAMEBUFFER, null)
      ..invalidateFramebuffer(
        web.WebGL2RenderingContext.FRAMEBUFFER,
        [
          web.WebGL2RenderingContext.DEPTH.toJS,
          web.WebGL2RenderingContext.STENCIL.toJS,
        ].toJS,
      );
  }
}

/// A canvas off the page, which hands its own buffer over as a bitmap.
final class _OffscreenPresenter extends _FramePresenter {
  final web.OffscreenCanvas _offscreen = web.OffscreenCanvas(1, 1);

  @override
  _Canvas get canvas => _Canvas._(_offscreen);

  @override
  web.ImageBitmap bitmapOf(WebGlContext context, Texture texture) {
    _finish(context, texture);
    return _offscreen.transferToImageBitmap();
  }
}

/// A page element that shows the frames of one map. Before anything else is
/// drawn in it, the frame it shows moves to the page as a bitmap.
final class _PagePresenter extends _FramePresenter {
  final web.HTMLCanvasElement _element = web.HTMLCanvasElement();
  final _Copy _copy = _Copy();

  @override
  bool get preserves => true;

  /// The frame the page shows in the element, and the map it is of.
  PageCanvas? _showing;
  Object? _shower;

  /// The map whose frame is drawn next, when the element is to show it.
  Object? _next;

  @override
  _Canvas get canvas => _Canvas._(_element);

  /// The frame shown is still in the element, as the context preserves it.
  void _makeRoom() {
    final showing = _showing;
    if (showing == null) return;
    _showing = _shower = null;
    if (showing.onTaken case final taken?) taken(_copy.of(_element));
  }

  @override
  void begin(WebGlContext context, Object shower, {required bool whole}) {
    if (!whole || !identical(_shower, shower)) {
      context._leavePass();
      _makeRoom();
    }
    _next = whole ? shower : null;
  }

  @override
  web.ImageBitmap bitmapOf(WebGlContext context, Texture texture) {
    context._leavePass();
    _makeRoom();
    _finish(context, texture);
    return _copy.of(_element);
  }

  @override
  PageImage frame(
    WebGlContext context,
    Texture texture,
    Object shower, {
    required bool whole,
  }) {
    if (!whole || !identical(_next, shower)) {
      return super.frame(context, texture, shower, whole: whole);
    }
    _finish(context, texture);
    _copy.drop();
    _shower = shower;
    return _showing = PageCanvas(_element);
  }

  @override
  void forget(Object shower) {
    if (identical(_shower, shower)) _showing = _shower = null;
    if (identical(_next, shower)) _next = null;
  }
}

/// Takes a bitmap from a page element, which hands none over itself.
class _Copy {
  web.OffscreenCanvas? _canvas;

  web.ImageBitmap of(web.HTMLCanvasElement element) {
    final copy = _canvas ??= web.OffscreenCanvas(1, 1);
    if (copy.width != element.width) copy.width = element.width;
    if (copy.height != element.height) copy.height = element.height;
    final context2d =
        copy.getContext('2d')! as web.OffscreenCanvasRenderingContext2D;
    context2d.drawImage(element, 0, 0);
    return copy.transferToImageBitmap();
  }

  /// Gives its memory back now, not when the browser next collects garbage.
  void drop() {
    _canvas
      ?..width = 0
      ..height = 0;
    _canvas = null;
  }
}

/// A canvas the context draws in directly: one made by
/// `transferControlToOffscreen` shows its frame a browser frame late now
/// and then.
final class _ElementPresenter extends _Presenter {
  _ElementPresenter() : super._();

  final web.HTMLCanvasElement _element = web.HTMLCanvasElement();
  final _Copy _copy = _Copy();

  /// The maps showing frames in the page. The canvas is one element, which
  /// only a map alone there can show.
  final Set<Object> _showers = {};

  /// The frame the page is showing in the canvas, for as long as its map
  /// keeps it.
  WeakReference<Texture>? _left;

  @override
  _Canvas get canvas => _Canvas._(_element);

  @override
  web.ImageBitmap bitmapOf(WebGlContext context, Texture texture) {
    context._blitTextureToCanvas(texture);
    final bitmap = _copy.of(_element);
    final left = _left?.target;
    if (left == null || identical(left, texture)) {
      _left = null;
    } else {
      // The page is showing the canvas, which the bitmap's texture is in.
      context._blitTextureToCanvas(left);
    }
    return bitmap;
  }

  @override
  PageImage frame(
    WebGlContext context,
    Texture texture,
    Object shower, {
    required bool whole,
  }) {
    _showers.add(shower);
    if (!whole || _showers.length > 1) {
      return super.frame(context, texture, shower, whole: whole);
    }
    context._blitTextureToCanvas(texture);
    if (!identical(_left?.target, texture)) _left = WeakReference(texture);
    return PageCanvas(_element);
  }

  @override
  void forget(Object shower) => _showers.remove(shower);
}
