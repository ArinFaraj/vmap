import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:vector_math/vector_math.dart' show Vector4;

import '../apart.dart';
import '../camera/view.dart';
import '../platform.dart' show imagePixels;
import 'frame_layers.dart';
import 'frame_show.dart';
import 'gpu_buffers.dart';
import 'gpu_device.dart';
import 'gpu_map_pass.dart';
import 'gpu_shim/gpu.dart' as gpu;
import 'make_texture.dart';
import 'pass_target.dart';

/// The textures frames are drawn into and the screen's size: a ring of
/// two, so one is drawn while the canvas shows the other, which [shown]
/// lays down. Flutter starts no frame before it has handed the GPU the one
/// before the last, and the GPU finishes reading a texture before it draws
/// into it again. On the web a frame leaves its texture as it is laid
/// down, so one is enough there.
class GpuFrames {
  GpuFrames({required this._multisample, this._keeps = false});

  final bool _multisample;

  /// Keeps what only some frames are drawn with: images until memory runs
  /// short, samples as long as this is there.
  final bool _keeps;
  late bool _msaa =
      _multisample && !kIsWeb && gpu.gpuContext.doesSupportOffscreenMSAA;

  int width = 0, height = 0;
  List<_FrameTarget> _ring = const [];
  int _next = 0;

  /// Whether a frame was begun and not kept, and whether the one kept still
  /// has its last commands to be sent.
  bool _begun = false, _unsent = false;

  /// The depth and stencil of the images the canvas shows, of the images
  /// a pass reads, and of the pictures an image fades from: on the web a
  /// pass read by another is drawn while that other is still drawing, so
  /// the two cannot share them, and the picture an image fades from is
  /// drawn beside both.
  gpu.Texture? _depth, _fedDepth, _beforeDepth;

  /// The images a pass reads, and the pictures an image fades from. The
  /// ring shares them, as each is read in the frame that draws it, and
  /// they go once no frame has asked for one, and the map has not moved, in
  /// [_lingers]: a moving map soon fades in the next tile, and a phone takes
  /// longer than a frame lasts to give one of them again.
  final List<PassTarget> _fed = [], _before = [];
  final Stopwatch _asked = Stopwatch(), _moved = Stopwatch();
  MapView? _seen;
  Timer? _letGo;
  static const _lingers = Duration(seconds: 1);

  PassTarget _ask(List<PassTarget> of, int index, PassTarget Function() make) {
    if (!_keeps) {
      _asked
        ..reset()
        ..start();
      _letGo ??= Timer(_lingers, _dropAsked);
    }
    if (index == of.length) of.add(make());
    return of[index];
  }

  void _dropAsked() {
    _letGo?.cancel();
    _letGo = null;
    final since = _moved.isRunning && _moved.elapsed < _asked.elapsed
        ? _moved.elapsed
        : _asked.elapsed;
    final left = _lingers - since;
    if (left > Duration.zero) {
      _letGo = Timer(left, _dropAsked);
      return;
    }
    _forgetAsked();
  }

  void _forgetAsked() {
    _letGo?.cancel();
    _letGo = null;
    final drop = [
      for (final target in _fed) target.texture,
      for (final target in _before) target.texture,
      ?_fedDepth,
      ?_beforeDepth,
    ];
    _fed.clear();
    _before.clear();
    _fedDepth = _beforeDepth = null;
    gpu.forgetFramebuffers(drop: drop);
  }

  /// The samples and their depth, when the device multisamples. Every
  /// image shares them: only the native backends multisample, and they run
  /// a frame's passes one after another. They are made for the first frame
  /// that is [sampled], and a flat map has none.
  ({gpu.Texture samples, gpu.Texture depth})? _multisampled;

  /// Whether the samples are drawn into once and looked at when they are made.
  /// On Android's emulator they may come out as something no pass can draw
  /// into: every multisampled frame is lost then without an error, and the map
  /// stands still for good.
  @visibleForTesting
  static bool provesSamples = GpuDevice.gles;

  /// How often the samples are made before the map goes without.
  static const _tries = 3;
  int _failed = 0;
  bool _unfit = false;

  /// How many samples to find unfit from now on.
  @visibleForTesting
  static int debugSpoiled = 0;

  void Function()? _onUnfit;

  Future<void> _prove(
    gpu.Texture samples,
    gpu.Texture depth,
    gpu.Texture into,
  ) async {
    try {
      final commands = gpu.gpuContext.createCommandBuffer();
      commands.createRenderPass(
        gpu.RenderTarget.singleColor(
          gpu.ColorAttachment(
            texture: samples,
            resolveTexture: into,
            storeAction: gpu.StoreAction.multisampleResolve,
            clearValue: debugSpoiled > 0 ? Vector4.zero() : Vector4(1, 0, 1, 1),
          ),
          depthStencilAttachment: gpu.DepthStencilAttachment(
            texture: depth,
            depthClearValue: 1,
          ),
        ),
      );
      if (debugSpoiled > 0) debugSpoiled--;
      commands.submit();
    } catch (_) {
      return;
    }
    final drawn = await _isDrawn(into);
    if (!identical(samples, _multisampled?.samples)) return;
    if (drawn) {
      _failed = 0;
      return;
    }
    _failed++;
    _unfit = true;
    _onUnfit?.call();
  }

  /// Whether the middle of [texture] has the colour [_prove] lays, and true
  /// where it cannot be told.
  static Future<bool> _isDrawn(gpu.Texture texture) async {
    final whole = texture.asImage();
    ui.Image? pixel;
    try {
      final recorder = ui.PictureRecorder();
      ui.Canvas(recorder).drawImageRect(
        whole,
        ui.Rect.fromLTWH(
          (texture.width ~/ 2).toDouble(),
          (texture.height ~/ 2).toDouble(),
          1,
          1,
        ),
        const ui.Rect.fromLTWH(0, 0, 1, 1),
        ui.Paint(),
      );
      final picture = recorder.endRecording();
      pixel = await picture.toImage(1, 1);
      picture.dispose();
      final bytes = await imagePixels(pixel);
      return bytes == null ||
          bytes.getUint8(0) > 127 &&
              bytes.getUint8(1) < 128 &&
              bytes.getUint8(2) > 127;
    } catch (_) {
      return true;
    } finally {
      pixel?.dispose();
      whole.dispose();
    }
  }

  /// Each heatmap layer's density, a quarter of the screen across as
  /// MapLibre's, and the depth and stencil their passes are drawn with.
  final List<PassTarget> _densities = [];
  gpu.Texture? _densityDepth;

  /// Whether this frame is multisampled: only the globe, raised ground and
  /// standing buildings are. A flat map's edges are cut at pixel centres,
  /// as MapLibre draws without its `antialias` option, where its fills'
  /// outlines and its lines' faded edges are what smooth them.
  bool get sampled => _sampled;
  bool _sampled = false;

  /// Runs once [sampled] has not changed for a while: what frames of the other
  /// kind were drawn with is let go then, some 130 MB for multisampled ones on
  /// a large screen. A phone was seen to give samples and depth memory too, 80
  /// MB for a multisampled frame. Making it anew may cost it a frame, so it
  /// waits longer, and keeps the little a flat map needs.
  Timer? _settling;
  bool _settled = false;
  static const _settles = Duration(seconds: 3);
  @visibleForTesting
  static Duration phoneSettles = const Duration(seconds: 20);

  /// Whether what no frame is drawn with now is there.
  bool get _holdsOther => (_sampled ? _depth : _multisampled) != null;

  /// Draws this frame [sampled] or not. [onSettled] asks for a frame.
  void sample(
    GpuDevice device,
    bool sampled, {
    required void Function() onSettled,
  }) {
    _onUnfit = onSettled;
    if (_unfit) {
      _unfit = false;
      if (_failed >= _tries) _msaa = false;
      _make(device);
    }
    sampled = sampled && _msaa;
    if (sampled != _sampled) {
      _sampled = sampled;
      _settling?.cancel();
      _settled = false;
      _settling = _keeps || !_msaa || sampled && !_desktop
          ? null
          : Timer(_desktop ? _settles : phoneSettles, () {
              _settling = null;
              if (!_holdsOther) return;
              _settled = true;
              onSettled();
            });
    }
    if (!_settled) return;
    _settled = false;
    // The textures go too: on Vulkan each keeps the first framebuffer made
    // for it, and that one its samples and depth.
    if (_holdsOther) _make(device);
  }

  static bool get _desktop => switch (defaultTargetPlatform) {
    TargetPlatform.linux ||
    TargetPlatform.macOS ||
    TargetPlatform.windows => true,
    _ => false,
  };

  /// One of what the frames are drawn into, to tell when they are collected.
  Object? get anyTarget => _ring.firstOrNull;

  /// Whether the samples of multisampled frames are there.
  @visibleForTesting
  bool get holdsSamples => _multisampled != null;

  /// Whether the device multisamples at all.
  bool get multisamples => _msaa;

  /// The images that only some frames are drawn with.
  List<Object> get debugKept => [for (final target in _before) target.texture];

  /// Frames the GPU has been given and not finished.
  int _inFlight = 0;

  /// How many before the last image is shown again instead. In a browser a
  /// fence is told of late, on a phone of 120 Hz up to two frames after its
  /// own, and one frame in twenty was shown again though the GPU kept up. The
  /// browser holds the page's own frames back when it cannot.
  @visibleForTesting
  static int mostInFlight = kIsWeb ? 8 : 2;

  /// Shows the last frame again every other frame, as a GPU that cannot
  /// keep up does, to see the map stay with its labels.
  bool debugReuseFrames = false;

  /// The last frame drawn, as the canvas shows it.
  final FrameShow shown = FrameShow();

  /// Makes the textures for a screen [width] by [height], when it changed.
  @apart
  void size(GpuDevice device, int width, int height) {
    if (width == this.width && height == this.height && _ring.isNotEmpty) {
      _steadyFor++;
      return;
    }
    if (width != this.width || height != this.height) _forgetAhead();
    this.width = width;
    this.height = height;
    _make(device);
  }

  /// Makes what the first frame is drawn into before it, one image a call.
  /// True as long as there was one to make, so that a frame of the app has one
  /// at most. Only where images are kept, and only before there is a frame to
  /// show: a map that is there goes on.
  @apart
  bool prepare(GpuDevice device, int width, int height) {
    if (!_keeps || kIsWeb || _ring.isNotEmpty) return false;
    if (width != this.width || height != this.height) {
      _forgetAhead();
      this.width = width;
      this.height = height;
    }
    if (_ahead.length < 2) {
      _ahead.add(_shown(device));
      return true;
    }
    if (!_msaa || _multisampled != null) return false;
    if (_samplesAhead case final samples?) {
      _samplesAhead = null;
      _useSamples(device, samples);
    } else {
      _samplesAhead = device.scratch(width, height, device.color, 4);
    }
    return true;
  }

  final List<FrameTexture> _ahead = [];
  gpu.Texture? _samplesAhead;

  void _forgetAhead() {
    for (final frame in _ahead) {
      frame.image?.dispose();
    }
    _ahead.clear();
    _samplesAhead = _multisampled = null;
  }

  void _make(GpuDevice device) {
    shown.drop();
    final old = _ring;
    _ring = const [];
    for (final frame in old) {
      frame.dispose();
    }
    _forgetAsked();
    _densities.clear();
    _densityDepth = null;
    _depth = null;
    if (_ahead.isEmpty) _multisampled = null;
    _readied = false;
    _steadyFor = 0;
    _ring = [
      for (var i = 0; i < (kIsWeb ? 1 : 2); i++)
        _FrameTarget(
          i < _ahead.length ? _ahead[i] : _shown(device),
          () => _shown(device),
          (index) => _ask(_fed, index, () => _makeFed(device)),
          (index) => _ask(_before, index, () => _makeBefore(device)),
        ),
    ];
    _ahead.clear();
    for (final frame in _ring) {
      gpu.gpuHost.page?.showsOnce(frame.map.target.texture);
    }
  }

  gpu.Texture _texture(GpuDevice device) => makeTexture(
    gpu.StorageMode.devicePrivate,
    width,
    height,
    format: device.color,
  );

  gpu.Texture _depthOf(GpuDevice device, {int samples = 1}) => device.scratch(
    width,
    height,
    gpu.gpuContext.defaultDepthStencilFormat,
    samples,
  );

  ({gpu.Texture samples, gpu.Texture depth})? _samples(GpuDevice device) {
    if (!_msaa || _multisampled != null) return _multisampled;
    return _useSamples(device, device.scratch(width, height, device.color, 4));
  }

  ({gpu.Texture samples, gpu.Texture depth}) _useSamples(
    GpuDevice device,
    gpu.Texture samples,
  ) {
    final made = _multisampled = (
      samples: samples,
      depth: _depthOf(device, samples: 4),
    );
    if (provesSamples) {
      unawaited(_prove(made.samples, made.depth, _texture(device)));
    }
    return made;
  }

  /// A texture for an image the canvas shows, the size of the screen. On
  /// the web an image is a copy, taken as the frame is laid down.
  FrameTexture _shown(GpuDevice device) {
    final texture = _texture(device);
    return (
      target: PassTarget.asking(
        texture,
        depth: () => _depth ??= _depthOf(device),
        multisampled: () => _samples(device),
      ),
      image: kIsWeb ? null : texture.asImage(),
    );
  }

  /// A texture for an image a pass reads, the size of the screen.
  PassTarget _makeFed(GpuDevice device) => PassTarget.asking(
    _texture(device),
    depth: () => _fedDepth ??= _depthOf(device),
    multisampled: () => _samples(device),
  );

  /// A texture for the picture an image fades from, the size of the
  /// screen.
  PassTarget _makeBefore(GpuDevice device) => PassTarget.asking(
    _texture(device),
    depth: () => _beforeDepth ??= _depthOf(device),
    multisampled: () => _samples(device),
  );

  /// What the frame's heatmap [index] adds its density up in.
  PassTarget density(GpuDevice device, int index) {
    final w = math.max(1, width ~/ 4), h = math.max(1, height ~/ 4);
    while (_densities.length <= index) {
      _densities.add(
        PassTarget(
          makeTexture(
            gpu.StorageMode.devicePrivate,
            w,
            h,
            format: device.densityFormat,
          ),
          depth: _densityDepth ??= device.scratch(
            w,
            h,
            gpu.gpuContext.defaultDepthStencilFormat,
            1,
          ),
        ),
      );
    }
    return _densities[index];
  }

  /// Whether [ready] is still to be called for the size the map has now.
  bool get hasToReady => _keeps && !kIsWeb && !_readied;
  bool _readied = false;

  /// Frames in a row of one size, and after how many it is taken to stay.
  int _steadyFor = 0;
  bool get steady => _steadyFor >= 5;

  /// Makes the picture an image fades from, and gives it the next time:
  /// a pass begun into it makes the rest of what it takes.
  PassTarget? ready() {
    final isMade = _before.isNotEmpty;
    final target = _ring.first._beforeAt(0);
    if (!isMade) return null;
    _readied = true;
    return target;
  }

  /// What the next frame is drawn into, which begins by clearing it.
  PassTarget get next => _ring[_next].map.target;

  /// Whether the app was left and what is drawn now would stay in memory.
  /// Flutter starts one more frame after an app is left. On OpenGL ES the
  /// screen is gone by then, Impeller holds the commands until it is back,
  /// and an engine that ends first never frees them or their buffers.
  static bool get left =>
      keepsUnseen && !SchedulerBinding.instance.framesEnabled;

  @visibleForTesting
  static bool keepsUnseen = GpuDevice.gles;

  /// Shows the last frame again for [view] when the GPU has fallen behind:
  /// a GPU that falls behind blocks the thread that queues more work for
  /// it, so while two frames are still in flight the last image is shown
  /// again and the frame comes back once one finishes. With [planes] the
  /// frame goes to the page's elements. An app that was [left] shows it
  /// again too.
  @apart
  bool showAgain(
    MapView view,
    int frame, {
    bool planes = false,
    bool left = false,
  }) {
    if (!shown.hasFrameFor(planes: planes) ||
        !(_inFlight >= mostInFlight ||
            left ||
            (debugReuseFrames && frame.isOdd))) {
      return false;
    }
    shown.again(view);
    return true;
  }

  /// The next frame of the ring to draw into, each of its passes made a
  /// [MapPass] by [passOn]: of the frame's tiles, or with `before` of the
  /// tiles it fades from, of which [mix] is how far it has.
  @apart
  FrameLayers begin({
    required MapPass Function(gpu.RenderPass pass, {required bool before})
    passOn,
    double? mix,
    double most = double.infinity,
    bool groundOnly = false,
  }) {
    // A frame never laid down, as when painting it threw, still sends the
    // pass it began.
    shown.sendText();
    _begun = true;
    final frame = _ring[_next]..rewind();
    _next = (_next + 1) % _ring.length;
    return FrameLayers(
      frame,
      mix: mix,
      most: most,
      groundOnly: groundOnly,
      passOn: (target, {required before}) {
        final commands = gpu.gpuContext.createCommandBuffer();
        return (
          pass: passOn(
            target.begin(commands, multisample: sampled),
            before: before,
          ),
          commands: commands,
        );
      },
    );
  }

  /// Ends [layers]' last image and keeps them, drawn for [view], as the
  /// frame to show, and hands the GPU its commands after [before], each
  /// image's after those of the images its pass reads. The pass of the image laid down at style run
  /// [textRun] is held back as [FrameShow.textPass], and goes last, when
  /// its image is laid down. [over] draws over all of it, the text too. On
  /// the web with [snapshot], each image is copied out of its texture when it is first laid down.
  @apart
  void finish(
    FrameLayers layers,
    MapView view,
    List<gpu.CommandBuffer> before,
    GpuHeap heap, {
    required int textRun,
    void Function(MapPass pass)? over,
    bool snapshot = true,
  }) {
    if (_seen case final seen? when !seen.sameCamera(view)) {
      _moved
        ..reset()
        ..start();
    }
    _seen = view;
    layers.close();
    final images = layers.images;
    final under = FrameShow.upTo(textRun, images.length, layers.splits) - 1;
    final held = under >= 0 ? images[under] : null;
    final last = held ?? images.last;
    before.forEach(_send);
    for (final image in images) {
      image.before.forEach(_send);
      if (identical(image, last)) continue;
      _send(image.commands);
      image.sent();
    }
    void send() {
      over?.call(last.pass);
      submit(last.commands, heap);
      last.sent();
      _unsent = false;
    }

    shown.keep(
      images,
      layers.splits,
      view,
      text: held == null ? null : TextPass(held.pass.renderPass, under, send),
      copies: kIsWeb && snapshot,
    );
    _begun = false;
    _unsent = true;
    if (held == null) send();
  }

  /// How many of the next submits fail, as on a GPU out of memory.
  int debugRefusals = 0;

  void _refuse() {
    if (debugRefusals == 0) return;
    debugRefusals--;
    throw StateError('refused');
  }

  void _send(gpu.CommandBuffer commands) {
    _refuse();
    commands.submit();
  }

  /// Hands the GPU [commands], a frame's last, counting the frame in
  /// [heap] until the GPU has finished it.
  @apart
  void submit(gpu.CommandBuffer commands, GpuHeap heap) {
    _inFlight++;
    heap.submitted++;
    try {
      _refuse();
      gpu.submitCounted(commands, () {
        _inFlight--;
        heap.finished();
      });
    } catch (_) {
      _inFlight--;
      heap.submitted--;
      rethrow;
    }
  }

  /// Goes back to the last frame the GPU took, after it refused some of the
  /// one being drawn, which is drawn again in the same textures.
  void refused() {
    _sendText();
    if (!_begun && !_unsent) return;
    if (_unsent) shown.undo();
    _begun = _unsent = false;
    _next = (_next - 1) % _ring.length;
  }

  void _sendText() {
    try {
      shown.sendText();
    } catch (_) {
      // Only ever called once the GPU is asked for no more of this frame.
    }
  }

  /// Lets go of what only some frames are drawn with.
  void trim() => _forgetAsked();

  void dispose() {
    _sendText();
    shown.dispose();
    _settling?.cancel();
    for (final frame in _ring) {
      frame.dispose();
    }
    _ring = const [];
    _forgetAhead();
    _settling?.cancel();
    _settling = null;
    _forgetAsked();
    _depth = null;
    _multisampled = null;
  }
}

/// What one frame of the ring draws into: the map's texture, one more for
/// each image laid over it, made the first time a frame asks for it, and
/// the images a pass reads, which the ring shares.
class _FrameTarget implements FrameTextures {
  _FrameTarget(this.map, this._makeShown, this._fedAt, this._beforeAt);

  @override
  final FrameTexture map;
  final FrameTexture Function() _makeShown;
  final PassTarget Function(int index) _fedAt, _beforeAt;
  final List<FrameTexture> _overlays = [];
  int _nextOverlay = 0, _nextFed = 0, _nextBefore = 0;

  /// Frames in a row that left the last overlay out, and after how many it
  /// is let go.
  int _spared = 0;
  static const _mostSpared = 120;

  /// Starts a frame, which takes the textures from the first again.
  void rewind() {
    _spared = _nextOverlay < _overlays.length ? _spared + 1 : 0;
    if (_spared > _mostSpared) {
      final overlay = _overlays.removeLast();
      overlay.image?.dispose();
      gpu.forgetFramebuffers(drop: [overlay.target.texture]);
      _spared = 0;
    }
    _nextOverlay = _nextFed = _nextBefore = 0;
  }

  @override
  PassTarget nextBefore() => _beforeAt(_nextBefore++);

  @override
  FrameTexture nextShown() {
    if (_nextOverlay == _overlays.length) _overlays.add(_makeShown());
    return _overlays[_nextOverlay++];
  }

  @override
  PassTarget nextFed() => _fedAt(_nextFed++);

  void dispose() {
    map.image?.dispose();
    for (final overlay in _overlays) {
      overlay.image?.dispose();
    }
  }
}
