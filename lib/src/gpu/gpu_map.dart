import 'dart:math' as math;
import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

import '../apart.dart';
import 'gpu_shim/gpu.dart' as gpu;
import 'ground_fog.dart';

import '../style/expr.dart';
import '../labels/sdf_text.dart';
import '../options.dart' show VmapEffects;
import '../render/map_renderer.dart';
import '../style/style_model.dart';
import '../tiles/extrusion.dart' show BuiltExtrusion;
import '../tiles/tiles.dart';
import '../trace.dart';

import 'gpu_buffers.dart';
import 'city_light.dart';
import 'custom_layers.dart';
import 'draws_ahead.dart';
import 'frame_layers.dart';
import 'gpu_device.dart';
import 'gpu_frames.dart';
import 'gpu_map_pass.dart';
import 'gpu_pipelines.dart';
import 'photo_ground.dart';
import 'sdf_text_gpu.dart';
import 'shader_bundle.dart';
import 'slow_gpu.dart';
import 'terrain_drape.dart';

/// What the renderer draws with once the device has made its pipelines.
typedef _Ready = ({
  GpuDevice device,
  Drape drape,
  SdfTextGpu sdf,
  CityLight city,
  DrawsAhead ahead,
});

final _bundle = 'packages/vmap/build/shaderbundles/$platformBundle';

/// Draws vmap's fill and line layers and its buildings on the GPU: every
/// tile in one call (or a few, past 76 style slots), lines widened in the
/// shader, buildings with a depth buffer. Set it as the engine's renderer;
/// where Flutter GPU is missing, [create] gives null and the canvas draws.
class GpuMap extends MapRenderer {
  GpuMap._(bool multisample, this._heap, [this._effects = VmapEffects.auto])
    : _multisample = multisample,
      _frames = GpuFrames(multisample: multisample);

  /// A renderer drawing with [library], its frames counted in [heap].
  @visibleForTesting
  factory GpuMap.withShaders(
    gpu.ShaderLibrary library,
    GpuHeap heap, {
    bool multisample = false,
  }) => GpuMap._(multisample, heap)
    .._context = gpu.gpuContext
    .._library = library;

  /// A renderer when this device runs Flutter GPU, otherwise null. With
  /// [multisample] false edges are cut at pixel centres, as MapLibre draws
  /// without its `antialias` option; the web never multisamples.
  static GpuMap? create({
    bool multisample = true,
    VmapEffects effects = VmapEffects.auto,
  }) {
    try {
      gpu.gpuContext;
      return GpuMap._(multisample, GpuHeap(), effects).._load();
    } catch (_) {
      return null;
    }
  }

  gpu.ShaderLibrary? _library;

  /// Made with the first frame drawn.
  _Ready? _made;

  @override
  SdfText? get sdfText {
    final sdf = _ready()?.sdf;
    return sdf != null && sdf.ready ? sdf : null;
  }

  /// The photo that roofs show, made for the first style that asks for it.
  PhotoGround? _photo;

  /// How often the photo was drawn.
  @visibleForTesting
  int get photoDraws => _photo?.draws ?? 0;

  /// How many pipelines for photo roofs are made.
  @visibleForTesting
  int get photoPipelines => _photo?.warmed ?? 0;

  final CustomLayers _custom = CustomLayers();

  final VmapEffects _effects;
  final SlowGpu _slow = SlowGpu();
  final Stopwatch _sinceFrame = Stopwatch();

  /// Whether this frame came late after the one before it. A browser that saves
  /// power holds a page to 30 frames a second, 33 ms each, which is not late. A
  /// longer gap is a map that stood still.
  bool _paceIsSlow() {
    final gap = _sinceFrame.elapsedMilliseconds;
    _sinceFrame
      ..reset()
      ..start();
    return gap > 40 && gap < 250;
  }

  final bool _multisample;
  GpuHeap _heap;
  GpuFrames _frames;
  int _frame = 0;

  /// What waits for later is given this: a closure made while a frame is
  /// drawn would keep all of that frame.
  void _askFrame() => onNeedsFrame?.call();

  /// Shows the last frame again every other frame, as a GPU that cannot
  /// keep up does, to see the map stay with its labels.
  @visibleForTesting
  set debugReuseFrames(bool reuse) => _frames.debugReuseFrames = reuse;

  /// The most a pass should hand from vertices to pixels, in bytes.
  @visibleForTesting
  set debugPassBytes(int bytes) => _ready()!.device.passBytes = bytes;

  /// How many images the last frame drew.
  @visibleForTesting
  int get images => _frames.shown.images;

  /// About the most bytes a pass of the last frame's images, and of what they
  /// read, handed from vertices to pixels.
  @visibleForTesting
  double debugMostBytes = 0;

  /// About what all vertices of the last frame handed on, in bytes.
  @visibleForTesting
  double debugFrameBytes = 0;

  /// Has the GPU refuse the next [count] submits.
  @visibleForTesting
  set debugRefusals(int count) => _frames.debugRefusals = count;

  /// Whether the pipelines of a style's own light are warmed up.
  @visibleForTesting
  bool get lightWarm => _made?.ahead.lit ?? false;

  /// Whether the last frame that was drawn left something fading or loading.
  @visibleForTesting
  bool get changing => _changing;

  /// Whether something is left to draw ahead.
  @visibleForTesting
  bool get drawsAhead => _made?.ahead.pending ?? false;

  /// Whether the shadows' textures are held.
  @visibleForTesting
  bool get holdsLight => _made?.city.hasMaps ?? false;

  /// Whether what only making the light map takes is there.
  @visibleForTesting
  bool get makesLight => _made?.city.hasMaking ?? false;

  /// What the last frame was drawn from; a tile uploaded before the next
  /// is painted from it too.
  RenderFrame? _in;

  @override
  bool get drawsIn3d => true;

  @override
  bool get fadesTiles => _fades;

  /// Whether tiles fade in, which draws the map twice: not where once is a
  /// lot for the GPU, or it was too slow before. A fade that runs is left
  /// to end.
  bool _fades = true;

  /// Whether the fade that runs is of the ground alone, from the first of its
  /// frames that would be a lot for the GPU to its end, and how far it was.
  bool _fadesGround = false;
  double _mixed = 0;

  /// About how much the vertices of the last frame's images, and of those
  /// they faded from, handed on, in bytes.
  double _lastBytes = 0;

  /// What [_library] and all else held on the GPU were made in.
  late gpu.GpuContext _context;

  Future<void> _load() async {
    final context = _context = gpu.gpuContext;
    gpu.onGpuLost(context, _takenBack);
    try {
      final library = await gpu.loadShaderLibraryAsync(_bundle);
      if (!identical(context, _context) || _disposed) return;
      if (library == null) throw StateError('no shader bundle at $_bundle');
      _library = library;
    } catch (e) {
      if (identical(context, _context)) _lose(e);
    }
  }

  @override
  bool supports(StyleSheet sheet) => _library != null && !_off;

  @override
  bool get loading => !_failed && (_library == null || _lost);

  bool get _off => _failed || _lost;

  bool _disposed = false;

  /// Set from when the browser takes the context back until there is
  /// another.
  bool _lost = false;

  /// When the browser took a context back lately. One that keeps doing so
  /// gets the canvas instead of a map made again and again.
  final List<Duration> _losses = [];
  final Stopwatch _clock = Stopwatch()..start();
  static const _mostLosses = 3, _lossesWithin = Duration(minutes: 1);

  Timer? _renewal;
  static const _firstRenewal = Duration(milliseconds: 100), _renewals = 7;

  /// Starts over in a new context: every tile is fetched and built again,
  /// as the GPU's copy was the only one.
  void _takenBack() {
    if (_off || _disposed) return;
    final now = _clock.elapsed;
    _losses
      ..removeWhere((at) => now - at > _lossesWithin)
      ..add(now);
    if (_losses.length > _mostLosses) {
      _giveUp(StateError('the browser keeps taking the WebGL context back'));
      return;
    }
    _lost = true;
    scheduleMicrotask(() {
      if (_disposed) return;
      _letGo();
      _library = null;
      _heap = GpuHeap();
      _frames = GpuFrames(multisample: _multisample);
      _frame = 0;
      _renew(_renewals, _firstRenewal);
      onNeedsFrame?.call();
    });
  }

  void _renew(int tries, Duration wait) {
    _renewal = Timer(wait, () {
      if (gpu.renewGpu()) {
        _lost = false;
        _load();
      } else if (tries > 1) {
        _renew(tries - 1, wait * 2);
      } else {
        _giveUp(StateError('the browser gives no new WebGL context'));
      }
    });
  }

  /// Set when the shaders or pipelines could not be made on this device,
  /// so the canvas draws the map.
  bool _failed = false;

  /// Made on the first frame drawn, never before: on OpenGL ES a pipeline
  /// made before the app has a surface can deadlock (flutter/flutter#193890).
  _Ready? _ready() {
    if (_off) return null;
    if (_made case final made?) return made;
    final library = _library;
    if (library == null) return null;
    try {
      final device = GpuDevice(
        GpuPipelines(library),
        _heap,
        fail: (e) =>
            gpu.isGpuLost(_context) ? _takenBack() : onFailure?.call(e),
      );
      final sdf = SdfTextGpu(
        device,
        library,
        guard: <T>(lost, draw) => _resting ? lost : _guard<T>(lost, draw),
      );
      if (kIsWeb) _startPipelines(device, sdf);
      final city = CityLight();
      return _made = (
        device: device,
        drape: Drape(device),
        sdf: sdf,
        city: city,
        ahead: DrawsAhead(device, sdf, city),
      );
    } catch (e) {
      _lose(e);
      return null;
    }
  }

  @override
  bool canBuild(LoadedTile tile) => tile.gpu?.held ?? false;

  @override
  bool makeReady(LoadedTile tile, double scale, Stopwatch clock, int deadline) {
    if (_resting) return false;
    return _upload(() {
      var data = tile.rendererData as TileGpu?;
      if (data == null) {
        data = TileGpu(tile, _heap);
        tile.keepForRenderer(data);
      }
      return data.send(clock, deadline);
    });
  }

  @override
  bool makeBuildingsReady(
    LoadedTile tile,
    List<BuiltExtrusion> buildings,
    Stopwatch clock,
    int deadline,
  ) {
    final data = tile.rendererData as TileGpu?;
    if (data == null || _resting) return false;
    return _upload(() => data.sendBuildings(buildings, clock, deadline));
  }

  bool _upload(bool Function() send) =>
      _guard(false, () => traced('vmap.gpu.upload', send));

  /// Frames a tile goes undrawn before [_trim] may take its memory: two
  /// seconds at 120 frames a second.
  static const _idleFrames = 240;

  /// Past [GpuHeap.idleLimits], lets the tiles drawn longest ago, and not
  /// lately, give their memory back; such a tile is fetched again if it
  /// shows again, a tile standing in meanwhile. One the view asks for keeps
  /// it, drawn or not. Tiles that alone hold a mostly free slab go too.
  @apart
  void _trim() {
    final (:most, :kept, :frames) = GpuHeap.idleLimits;
    final over = _heap.used > most;
    if (!over && _frame % _idleFrames != 0) return;
    final asked = _heap.tiles.fold(0, (a, b) => math.max(a, b.tile.usedFrame));
    final idle = [
      for (final data in _heap.tiles)
        if (_frame - data.drawnFrame > _idleFrames &&
            data.tile.usedFrame < asked &&
            !data.tile.standsIn)
          data,
    ]..sort((a, b) => a.drawnFrame - b.drawnFrame);
    if (!over) {
      for (final data in {
        ..._heap.scattered(idle),
        if (frames != null)
          ...idle.where((data) => _frame - data.drawnFrame > frames),
      }) {
        data.tile.releaseRenderer();
      }
      return;
    }
    for (final data in idle) {
      if (_heap.used <= kept) break;
      data.tile.releaseRenderer();
    }
  }

  @override
  void trimMemory() {
    _made?.drape.trim();
    _releaseUndrawn();
  }

  void _releaseUndrawn() {
    for (final data in [..._heap.tiles]) {
      if (data.drawnFrame < _drawnFrame) data.tile.releaseRenderer();
    }
    _heap.shrink();
  }

  /// The last frame that was drawn and not shown again, whose tiles show.
  int _drawnFrame = 0;

  /// Whether the last frame that was drawn left something fading or loading,
  /// and whether one has been shown again since: that asks for another frame
  /// too, though nothing changes.
  bool _changing = false, _shownAgain = false;

  @override
  bool paint(ui.Canvas canvas, RenderFrame f) {
    f.stats.compiling = _made?.ahead.pending ?? false;
    if (!_shownAgain) _changing = f.stats.busy;
    _shownAgain = true;
    return _guard(true, () => _paint(canvas, f));
  }

  /// Runs [draw], the frame's work on the GPU. Where the device refuses a
  /// texture, a buffer or a command buffer in it, [lost] is answered.
  T _guard<T>(T lost, T Function() draw) {
    try {
      return draw();
    } catch (e) {
      if (kIsWeb) {
        _lose(e);
      } else {
        _setBack(e);
      }
      return lost;
    }
  }

  /// When the device refused a frame lately, and when the next is tried. One
  /// that keeps refusing gets the canvas.
  final List<Duration> _refusals = [];
  Duration _retryAt = Duration.zero;
  static const _mostRefusals = 5, _refusalsWithin = Duration(minutes: 1);
  static const _firstRest = Duration(milliseconds: 100);

  /// Whether the last refusal was too short ago to ask the device again.
  bool get _resting => _refusals.isNotEmpty && _clock.elapsed < _retryAt;

  /// Drops the frame the device refused and shows the last one it took until
  /// it is asked again, each time after twice the wait. Most refusals are for
  /// want of memory, so what the map can do without is let go, and from the
  /// second on the shadows too, unless the app asked for them.
  void _setBack(Object error) {
    if (_off || _disposed) return;
    final now = _clock.elapsed;
    _refusals
      ..removeWhere((at) => now - at > _refusalsWithin)
      ..add(now);
    if (_refusals.length > _mostRefusals) {
      _giveUp(error);
      return;
    }
    _retryAt = now + _firstRest * (1 << (_refusals.length - 1));
    if (_refusals.length > 1) _slow.find();
    _frames.refused();
    if (_in case final f?) _frames.shown.again(f.view);
    scheduleMicrotask(_shed);
    onSetback?.call(error);
  }

  /// Lets go of what the frame that shows is not drawn from, and of what
  /// refused commands may have left half drawn.
  void _shed() {
    if (_off || _disposed) return;
    _made?.drape.forget();
    _photo?.forget();
    _made?.city.rest();
    _frames.trim();
    _releaseUndrawn();
  }

  /// Starts over where the browser took the context back, and otherwise
  /// gives the map to the canvas.
  void _lose(Object error) {
    if (_off || _disposed) return;
    if (gpu.isGpuLost(_context)) {
      _takenBack();
    } else {
      _giveUp(error);
    }
  }

  /// Gives the map to the canvas. A pass held for the frame's text is sent,
  /// as no later GPU frame will send it, and what the GPU held is let go
  /// once the frame, which may still lay its images, ends.
  void _giveUp(Object error) {
    _failed = true;
    _frames.refused();
    scheduleMicrotask(_letGo);
    onFailure?.call(error);
  }

  @apart
  bool _paint(ui.Canvas canvas, RenderFrame f) {
    final RenderFrame(
      :view,
      :origin,
      :sheet,
      :fallback,
      :ideal,
      :context,
      :styleZoom,
      :devicePixelRatio,
    ) = f;
    _in = f;
    final made = _ready();
    if (made == null) return true;
    final (:device, :drape, :sdf, :city, :ahead) = made;
    sdf.aimApart(f.planes);
    final GpuDevice(pipelines: p, :host, :blocks, :sprites, :paints, :ramps) =
        device;
    final terrain = f.terrain;
    if (_resting) {
      _frames.shown.again(view);
      return true;
    }
    // Raised ground wears patterns, and does not ask for their pixels itself.
    sprites
      ..sheet = f.sprites
      ..current();
    _frame++;
    _heap.frame = _frame;
    traced('vmap.gpu.topup', _heap.topUp);
    traced('vmap.gpu.trim', _trim);
    final width = (view.width * devicePixelRatio).round();
    final height = (view.height * devicePixelRatio).round();
    if (width <= 0 || height <= 0) return false;
    _frames
      ..size(device, width, height)
      ..sample(
        device,
        _frames.multisamples &&
            (view.globe != null ||
                terrain != null ||
                CustomLayers.needSamples(f.custom) ||
                (view.pitch > 0 && sheet.extrusions.any(f.shows))),
        onSettled: _askFrame,
      );
    // Making a pipeline compiles its shaders on this thread, which on iOS
    // is the app's main thread. The first frame makes only the pipelines it
    // draws with, those after it one more each, and the third the text's
    // where labels are shown, its labels on the canvas until then.
    gpu.gpuHost.page?.begins(
      _frames.shown,
      whole: f.oneImage && !(f.planes?.waits ?? true),
    );
    if ((kIsWeb || _frame >= 2) && sheet.sky != null) {
      if (sheet.projection.globeAt(0) > 0) {
        p.makeAir();
        if (sheet.terrain != null) p.makeGlobeGround();
      }
      if (sheet.look == null) p.makeFog();
    }
    if (_frame >= 3 && f.labelsVisible) sdf.build();
    final left = GpuFrames.left;
    final again = _frames.showAgain(
      view,
      _frame,
      planes: f.planes != null,
      left: left,
    );
    if (_effects == VmapEffects.auto && city.mapped) {
      _slow.count(late: kIsWeb ? _paceIsSlow() : again && !left);
    }
    if (again) {
      f.stats.gpuFramesReused++;
      if (left) {
        SchedulerBinding.instance.scheduleFrameCallback((_) => _askFrame());
      }
      return true;
    }
    _shownAgain = false;
    // A render pass encodes into a command buffer of its own: Metal allows
    // one open encoder per buffer. They run in the order submitted.
    final buffers = <gpu.CommandBuffer>[];
    host.reset();
    blocks
      ..fog(sheet, context, view)
      ..light(sheet.light, view)
      ..clipPerPixel = (2 / view.width, 2 / view.height);
    blocks.frame
      ..[26] = devicePixelRatio
      ..[27] = 1;
    traced('vmap.gpu.paints', () {
      ramps.update(sheet, context);
      paints.begin(f);
    });
    // Past 60 degrees MapLibre's far plane ends the ground short of the
    // horizon; raised ground nearer than it still rises above that line.
    final clip = view.clipMatrix(
      originX: origin.dx,
      originY: origin.dy,
      far: view.pitch > 60
          ? view.farDistance / view.cameraToCenterDistance
          : 20,
    );
    final globe = view.globe;
    final raised = terrain != null || globe != null;
    if (terrain == null) device.heights.rest();
    final custom = _custom.begin(
      f,
      device,
      clip,
      sampled: _frames.sampled,
      onReady: _askFrame,
    );
    // The drape is drawn before the frame's own pass, which samples it.
    if (raised) {
      final laid = terrain == null ? null : custom?.laid;
      traced('vmap.gpu.drape', () => drape.drawAtlas(buffers, f, [...?laid]));
    } else {
      drape.rest();
    }
    final lit = sheet.look != null && globe == null;
    city.casts = switch (_effects) {
      VmapEffects.full => true,
      VmapEffects.reduced => false,
      VmapEffects.auto => !_slow.found,
    };
    if (!lit) city.rest();
    if (_frame >= 2) {
      traced(
        'vmap.gpu.ahead',
        () => ahead.draw(
          buffers,
          f,
          sampled: _frames.sampled,
          multisamples: _frames.multisamples,
          into: _frames.next,
          changing: _changing,
        ),
      );
    }
    final lightWaits =
        lit &&
        traced(
          'vmap.gpu.light',
          () => city.update(
            device,
            buffers,
            f,
            clip,
            heavy: _lastBytes > device.passBytes,
          ),
        );
    final heats = traced(
      'vmap.gpu.heats',
      () => _heats(device, buffers, f, clip),
    );
    final fadesFrom = f.before;
    final groundOnly =
        _fadesGround && fadesFrom != null && fadesFrom.mix >= _mixed;
    final layers = traced(
      'vmap.gpu.begin',
      () => _frames.begin(
        mix: fadesFrom?.mix,
        most: kIsWeb ? double.infinity : device.passBytes.toDouble(),
        groundOnly: groundOnly,
        passOn: (pass, {required before}) => before
            ? MapPass.before(
                device,
                pass,
                f,
                clip,
                fadesFrom!,
                sampled: _frames.sampled,
              )
            : MapPass(device, pass, f, clip, sampled: _frames.sampled),
      ),
    );
    if (lit) layers.setUpPasses((pass) => pass.city = city);
    final photo = _photoFor(device, drape, buffers, f, clip, layers);
    // The raised ground holds every vector layer, laid after the
    // backgrounds and rasters under the labels.
    if (raised) layers.splits.add((sheet.labelsRun - 1, 0));
    gpu.BufferView? uniforms(Float32List? values) =>
        values == null ? null : host.emplace(ByteData.sublistView(values));
    final sky = uniforms(f.air?.sky), air = uniforms(f.air?.air);
    final fog = terrain != null
        ? null
        : GroundFog.of(sheet, context, view, devicePixelRatio);
    final fogOnHills = terrain == null || globe == null
        ? null
        : GroundFog.onGlobe(
            sheet,
            context,
            view,
            devicePixelRatio,
            blocks.frame,
          );
    // Fog is laid by the ground's depth, and MapLibre's air is mixed with all
    // of the globe, and hills hide what stands behind them by their depth,
    // so with them all is in one image.
    layers.cuts =
        !kIsWeb &&
        terrain == null &&
        fog == null &&
        (air == null || sheet.look != null);
    final skyIsOver = f.air?.isOver ?? false;
    final skyIsPast = f.air?.isPast ?? false;
    final skyOver = skyIsOver
        ? (MapPass into) => into.fill(
            p.globeSky,
            p.globeSkyInfo,
            sky!,
            until: f.air!.skyUntil,
          )
        : null;
    void layGround(MapPass into, {required bool unseen}) {
      into
        ..groundBytes = drape.drawGround(
          into.renderPass,
          terrain!,
          view,
          origin,
          clip,
          toned: sheet.look != null,
          fog: fogOnHills,
          unseen: unseen,
        )
        ..bytes += into.groundBytes;
    }

    traced('vmap.gpu.draw', () {
      if (!raised) return _layOut(layers, f, heats, _Layout.flat, custom, fog);
      // The flat layers are in the drape; the ground and buildings stand
      // in the frame with depth. With terrain MapLibre draws the map into
      // a texture laid over the ground, as the drape is; without, onto
      // the sphere.
      layers.each((into) {
        final pass = into.renderPass;
        if (sky != null && !skyIsOver && !skyIsPast) {
          into.fill(p.globeSky, p.globeSkyInfo, sky, until: f.air!.skyUntil);
        }
        if (globe != null && terrain == null) {
          drape.drawGlobe(pass, globe, view, origin, clip);
        } else {
          layGround(into, unseen: false);
        }
        if (sky != null && skyIsPast) {
          for (final where in SkyFill.values) {
            into.fill(
              p.globeSky,
              p.globeSkyInfo,
              sky,
              until: f.air!.skyUntil,
              sky: where,
            );
          }
        }
      });
      if (terrain != null) {
        layers.ground = (into) => layGround(into, unseen: true);
      }
      if (!drape.holdsVectors) {
        layers.setUpPasses((pass) => pass.globe = globe);
        _layOut(layers, f, heats, _Layout.globe, null, fog, skyOver);
      } else {
        if (skyOver != null) layers.each(skyOver);
        if (fog != null) {
          layers.each(
            (pass) => pass
              ..globe = globe
              ..layFog(fog),
          );
        }
        // Circles and heatmaps stand on raised ground.
        layers.setUpPasses(
          (pass) => pass
            ..city = lit ? city : null
            ..raise = terrain != null
            ..standing = true
            ..globe = globe,
        );
        _layOut(layers, f, heats, _Layout.standing, null, null);
      }
      for (final building in sheet.extrusions) {
        if (!layers.showsBuildings(building)) continue;
        _addBuildings(layers, f, building, custom);
      }
      custom?.drawAll(layers);
    });
    traced(
      'vmap.gpu.submit',
      () => _frames.finish(
        layers,
        view,
        buffers,
        _heap,
        textRun: sheet.labelsRun,
        over: air == null
            ? null
            : (pass) => pass.fill(
                p.air,
                p.airInfo,
                air,
                blend: sheet.look == null ? screenBlend : null,
                until: f.air!.airUntil,
              ),
        snapshot: f.planes == null,
      ),
    );
    _drawnFrame = _frame;
    debugMostBytes = layers.mostBytes;
    _lastBytes = layers.bytes + layers.bytesBefore;
    debugFrameBytes = _lastBytes + (lit ? city.bytes : 0);
    _fadesGround = layers.groundOnly;
    _mixed = fadesFrom?.mix ?? 0;
    if (fadesFrom == null && !kIsWeb) {
      _fades = !_slow.found && layers.bytes <= device.passBytes * 0.6;
    }
    _drawAheadLater(ahead);
    f.stats.compiling = ahead.pending;
    return lightWaits ||
        sprites.loading ||
        drape.sending ||
        _custom.loading ||
        (photo?.busy ?? false) ||
        (custom?.moving ?? false) ||
        (f.labelsVisible && sdf.unbuilt) ||
        _frame < 2;
  }

  /// Draws the photo for the roofs of the buildings of [layers] and has them
  /// stand, when the style has photo roofs and any building with height is on
  /// the screen. Null when none is.
  @apart
  PhotoGround? _photoFor(
    GpuDevice device,
    Drape drape,
    List<gpu.CommandBuffer> buffers,
    RenderFrame f,
    Float64List clip,
    FrameLayers layers,
  ) {
    if (f.sheet.photo < 0) {
      _photo?.rest();
      return null;
    }
    final photo = _photo ??= PhotoGround(device, drape);
    if (_frame >= 3) {
      photo.warmUp(
        buffers,
        multisample: _frames.multisamples && !GpuDevice.gles,
      );
    }
    // The buildings come up once all it takes is made.
    if (!photo.isWarm) return photo;
    if (f.photo != null) {
      layers.setUpPasses((pass) => pass.photo = photo);
      if (f.sheet.extrusions.any(
        (e) => f.shows(e) && f.heightOf(e) > 0 && layers.seesBuildings(e),
      )) {
        photo.draw(buffers, f, clip);
        if (photo.grown > 0) return photo;
        layers.setUpPasses((pass) => pass.photo = null);
        return photo;
      }
      layers.setUpPasses((pass) => pass.photo = null);
    }
    photo.rest();
    return null;
  }

  /// Asks for the frame that draws ahead next. The map is not busy with it: an
  /// app may take it to be at rest.
  void _drawAheadLater(DrawsAhead ahead) {
    if (ahead.pending) _aheadLater ??= Timer(ahead.pause, _drawAhead);
  }

  void _drawAhead() {
    _aheadLater = null;
    _askFrame();
  }

  Timer? _aheadLater;

  static void _addBuildings(
    FrameLayers layers,
    RenderFrame f,
    ExtrusionLayer building,
    CustomDraws? custom, {
    bool fogToCome = false,
  }) => layers.buildings(
    building,
    _opacityOf(building, f.context),
    shown: f.looksAfter(building) ? f.shown : 1,
    alone:
        !kIsWeb &&
        !fogToCome &&
        custom == null &&
        f.sheet.extrusions.length == 1,
    parts: !kIsWeb,
  );

  static double _opacityOf(ExtrusionLayer building, EvalContext context) =>
      (asNumber(building.opacity(context)) ?? 1).clamp(0.0, 1.0);

  /// Draws the style's runs into [layers] in order, as [layout] lays them,
  /// each heatmap run coloured from its density in [heats] and [fog] laid
  /// over the last layer that lies on the ground, or [skyOver] over all that
  /// is under the labels.
  @apart
  void _layOut(
    FrameLayers layers,
    RenderFrame f,
    Map<StyleRun, Heat> heats,
    _Layout layout,
    CustomDraws? custom,
    GroundFog? fog, [
    void Function(MapPass)? skyOver,
  ]) {
    final RenderFrame(:sheet, :context) = f;
    final flat = layout == _Layout.flat;
    final splits = flat ? _FlatSplits(layers, sheet.labelsRun) : null;
    final lay =
        skyOver ??
        (flat && sheet.look != null && (_made?.city.lays ?? false)
            ? (MapPass into) => into.layLight()
            : null);
    var laid = lay == null;
    final (fogRun, fogLayer) = fog == null
        ? (-1, -1)
        : sheet.lastOnGround(f.styleZoom);
    var fogToCome = fogRun >= 0;
    void layFog(int index) {
      fogToCome = false;
      splits?.drawn(index);
      layers
        ..flush()
        ..each((into) => into.layFog(fog!));
    }

    // What stands shares its depth, in one image.
    void drawCustom(int at, FrameLayers layers) {
      layers.cuts = false;
      custom!.drawAt(at, layers);
    }

    // Under the labels, over all else: before what goes over the labels.
    var topped = custom == null || !custom.holds(CustomDraws.top);
    void top() {
      if (topped) return;
      topped = true;
      splits?.drawn(sheet.labelsRun - 1);
      drawCustom(CustomDraws.top, layers);
    }

    for (final (index, run) in sheet.runs.indexed) {
      final vector = run.source >= 0;
      if (index >= sheet.labelsRun) {
        if (!laid) {
          laid = true;
          layers
            ..flush()
            ..each(lay!);
        }
        top();
      }
      if (!vector && index == fogRun) {
        splits?.before(index, run);
        layFog(index);
        continue;
      }
      if (vector && (custom?.holds(run.first) ?? false)) {
        splits?.before(index, run);
        drawCustom(run.first, layers);
      }
      final heat = heats[run];
      if (vector && heat == null && sheet.layers[run.first] is HeatmapLayer) {
        continue;
      }
      final building = flat && vector ? sheet.extrusionAt(run) : null;
      // An image over the labels is handed to the canvas whole every frame,
      // so a layer there with nothing in view takes none. Buildings are held
      // apart from a tile's layers, and a heatmap colours the view where
      // nothing adds up too.
      if (flat &&
          vector &&
          index >= sheet.labelsRun &&
          building == null &&
          heat == null &&
          !layers.holds(run)) {
        continue;
      }
      splits?.before(index, run);
      if (!laid && building != null) {
        laid = true;
        layers
          ..flush()
          ..each(lay!);
      }
      if (!vector) continue;
      if (building != null) {
        if (!layers.showsBuildings(building)) continue;
        _addBuildings(layers, f, building, custom, fogToCome: fogToCome);
        layers.cuts = false;
      } else if (heat != null) {
        layers.heat(heat);
      } else if (layout != _Layout.standing &&
          sheet.layerBlend.containsKey(run.first)) {
        if (layers.holds(run)) {
          layers.blended(
            sheet.layerBlend[run.first]!,
            sheet.runOpacity(run, context) ?? 1,
            (into) => into.drawRuns([run]),
          );
        }
        if (index == fogRun) layFog(index);
      } else {
        var from = run.first;
        for (var at = from + 1; at < run.end; at++) {
          final foggy = index == fogRun && at == fogLayer + 1;
          final holds = custom?.holds(at) ?? false;
          if (!foggy && !holds) continue;
          layers.add(StyleRun.vector(run.source, from, at), null);
          if (foggy) layFog(index);
          if (holds) drawCustom(at, layers);
          from = at;
        }
        layers.add(
          from == run.first ? run : StyleRun.vector(run.source, from, run.end),
          layout == _Layout.standing ? null : sheet.runOpacity(run, context),
        );
        if (index == fogRun && run.end == fogLayer + 1) layFog(index);
      }
    }
    layers.flush();
    if (!laid) layers.each(lay!);
    top();
  }

  static const Map<StyleRun, Heat> _noHeats = {};

  /// The points of each heatmap run that shows, added up in a texture of
  /// its own. They are drawn before the frame's own passes, which sample
  /// them.
  @apart
  Map<StyleRun, Heat> _heats(
    GpuDevice device,
    List<gpu.CommandBuffer> buffers,
    RenderFrame f,
    Float64List clip,
  ) {
    var heats = _noHeats;
    for (final run in f.sheet.runs) {
      if (run.source < 0) continue;
      final heat = f.sheet.layers[run.first];
      if (heat is! HeatmapLayer) continue;
      final row = device.ramps.gradientOf(run.first);
      final opacity = (asNumber(heat.opacity(f.context)) ?? 1).clamp(0.0, 1.0);
      if (row == null || opacity <= 0) continue;
      if (identical(heats, _noHeats)) heats = {};
      heats[run] = (
        density: _drawDensity(device, buffers, run, heats.length, f, clip),
        row: row,
        opacity: opacity,
      );
    }
    return heats;
  }

  /// Makes every pipeline at once. On the web that only starts their
  /// shaders compiling, all in parallel, and the first bind of each takes
  /// its result, so the frames' schedule in [_paint] finds them made.
  @apart
  void _startPipelines(GpuDevice device, SdfTextGpu sdf) {
    device.pipelines.makeAll();
    if (_in?.labelsVisible ?? false) sdf.start();
  }

  /// Adds up the kernels of heatmap [run]'s points into the frame's
  /// density texture [index], in a command buffer of its own added to
  /// [buffers].
  gpu.Texture _drawDensity(
    GpuDevice device,
    List<gpu.CommandBuffer> buffers,
    StyleRun run,
    int index,
    RenderFrame f,
    Float64List clip,
  ) {
    final density = _frames.density(device, index);
    final commands = gpu.gpuContext.createCommandBuffer();
    buffers.add(commands);
    MapPass(device, density.begin(commands), f, clip)
      ..adding = true
      ..raise = f.terrain != null
      ..globe = f.view.globe
      ..drawRuns([run]);
    return density.texture;
  }

  @override
  void takePictures(Iterable<RasterPiece> rasters) =>
      _made?.drape.takePictures(rasters);

  @override
  bool textIntoMap() {
    if (_off) return false;
    final sdf = _made?.sdf;
    final pass = _frames.shown.textPass;
    if (sdf == null || !sdf.ready || pass == null) return false;
    sdf.drawInto(pass);
    return true;
  }

  @override
  bool presentUntil(ui.Canvas canvas, int run) {
    if (_off) return false;
    bool lay() {
      _frames.shown.presentUntil(
        canvas,
        run,
        warps: _in?.terrain == null,
        planes: _in?.planes,
      );
      return false;
    }

    // Laying a frame down sends its last commands. Where the device refuses
    // them, the frame before it is laid instead.
    if (!_guard(true, lay)) return false;
    if (!_off) lay();
    return true;
  }

  @override
  void dispose() {
    _disposed = true;
    _renewal?.cancel();
    gpu.onGpuLost(_context, _takenBack, listen: false);
    _letGo();
  }

  /// Lets go of everything it holds on the GPU; called again, it does
  /// nothing more.
  void _letGo() {
    _aheadLater?.cancel();
    _aheadLater = null;
    for (final data in [..._heap.tiles]) {
      data.tile.releaseRenderer();
    }
    _heap.clear();
    _made?.sdf.dispose();
    _made?.city.rest();
    _made?.drape.forget();
    _custom.clear();
    _photo?.forget();
    _photo = null;
    _made = null;
    _in = null;
    final frame = _frames.anyTarget;
    _frames.dispose();
    if (frame != null) gpu.collectSoon(frame);
  }
}

/// Where a flat frame's images end. A background or raster after vector
/// layers is laid by the canvas between their images, and what comes after
/// the style's last symbol layer over the labels, so the style's order
/// holds.
class _FlatSplits {
  _FlatSplits(this._layers, this._labelsRun);

  final FrameLayers _layers;
  final int _labelsRun;
  bool _drawnSinceSplit = false, _underLabels = true;

  /// Notes that something was drawn before run [index] + 1 that no run of the
  /// style stands for.
  void drawn(int index) {
    if (_drawnSinceSplit) return;
    _layers.splits.add((
      index,
      _layers.splits.isEmpty ? 0 : _layers.images.length - 1,
    ));
    _drawnSinceSplit = true;
  }

  /// Ends the image drawn so far when the canvas draws between it and run
  /// [index], and notes each image's first vector run.
  void before(int index, StyleRun run) {
    final over = index >= _labelsRun;
    if (_drawnSinceSplit && (run.source < 0 || (over && _underLabels))) {
      _layers.split();
      _drawnSinceSplit = false;
    }
    _underLabels = !over;
    if (run.source >= 0) drawn(index);
  }
}

/// How a frame's runs are laid out: flat, standing on raised ground, or
/// drawn onto the globe's sphere.
enum _Layout { flat, standing, globe }
