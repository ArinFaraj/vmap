import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;

import '../apart.dart';
import '../render/map_renderer.dart';
import '../style/expr.dart';
import '../style/look.dart';
import '../style/style_model.dart';
import '../terrain/terrain.dart' show perMetreAt;
import '../tiles/built_tile.dart' show tileExtent;
import '../tiles/tiles.dart';
import 'gpu_device.dart';
import 'gpu_pipelines.dart';
import 'gpu_shim/gpu.dart' as gpu;
import 'make_texture.dart';
import 'parts_in_view.dart';
import 'pass_target.dart';

/// The light of a style with a [MapLook] on its buildings and flat ground.
///
/// The buildings around the view are drawn into two maps of two squares, near
/// and far: how high they stand as the sun sees them, and as seen from
/// straight above. A soft map is made from both: how open the sky is, and the
/// ground's soft shadows. They are held to the ground and made again only when
/// the view leaves them or a tile comes or goes, so a moving frame just reads
/// the first and the soft one. The other is let go once none was made for
/// [_lingers].
class CityLight {
  static const width = int.fromEnvironment(
    'VMAP_LIGHT_MAP',
    defaultValue: 2048,
  );
  static const _softWidth = width ~/ 2;

  /// The far map's span over the near one's.
  static const _farther = 4.0;

  /// Heights take two bytes. Native ones stay in four: Flutter's OpenGL ES
  /// backend draws no format of one or two on some phones.
  static const _heights = kIsWeb
      ? gpu.PixelFormat.r8g8UNormInt
      : gpu.PixelFormat.r8g8b8a8UNormInt;

  PassTarget? _cast, _top, _soft;
  gpu.Texture? _depth;
  Timer? _made;
  static const _lingers = Duration(seconds: 2);
  double _nearX = 0, _nearY = 0, _farX = 0, _farY = 0, _half = 0;
  Object? _place0;
  Set<LoadedTile> _held = const {};

  /// The tiles of [_held] whose buildings were still rising as it was made,
  /// and how much of their shade waits for them.
  Set<LoadedTile> _rising = const {};
  double _waits = 0;
  final Stopwatch _clock = Stopwatch();
  bool _mapped = false;

  /// Frames since the light map was last read.
  int _idle = 0;

  /// Whether the last frame read the light map.
  bool get mapped => _mapped;

  /// Whether buildings cast shadows; without, the light map is let go.
  bool casts = true;

  /// Whether the last frame has shadows or haze for the ground.
  bool get lays => _mapped || _hazy > 0;
  double _hazy = 0;

  /// How long the light map waits to be made again for tiles that came.
  @visibleForTesting
  static int remakesMs = 250;

  /// Times the light map was made, for the bench.
  static int made = 0;

  final Float32List _look = Float32List(36);
  late final ByteData _lookBytes = ByteData.sublistView(_look);
  final Float32List _screen = Float32List(12);
  late final ByteData _screenBytes = ByteData.sublistView(_screen);
  final Float32List _info = Float32List(8);
  late final ByteData _infoBytes = ByteData.sublistView(_info);

  late double _world, _originX, _originY, _perMetre;

  static final _nearest = gpu.SamplerOptions(
    minFilter: gpu.MinMagFilter.nearest,
    magFilter: gpu.MinMagFilter.nearest,
    widthAddressMode: gpu.SamplerAddressMode.clampToEdge,
    heightAddressMode: gpu.SamplerAddressMode.clampToEdge,
  );
  static final _linear = gpu.SamplerOptions(
    minFilter: gpu.MinMagFilter.linear,
    magFilter: gpu.MinMagFilter.linear,
    widthAddressMode: gpu.SamplerAddressMode.clampToEdge,
    heightAddressMode: gpu.SamplerAddressMode.clampToEdge,
  );

  /// Whether every pipeline of the light has been drawn with once.
  bool get warm => _warmed > 3;
  int _warmed = 0;
  final Stopwatch _compiling = Stopwatch();

  /// Draws nothing with each pipeline of the light once, one a frame, ahead
  /// of the first building in view, whose frame would wait for them all.
  /// Where making a pipeline only starts its shaders compiling, as in a
  /// browser, they get [compile] to finish first, so no frame waits.
  @apart
  void warmUp(
    GpuDevice device,
    List<gpu.CommandBuffer> buffers, {
    required Duration compile,
    required bool multisample,
  }) {
    if (warm) return;
    final GpuDevice(pipelines: p, :host) = device;
    if (compile > Duration.zero) {
      if (!_compiling.isRunning) {
        p.makeLight();
        _compiling.start();
      }
      if (_compiling.elapsed < compile) return;
    }
    const size = 4;
    PassTarget target(gpu.PixelFormat format) => PassTarget(
      makeTexture(gpu.StorageMode.devicePrivate, size, size, format: format),
      depth: device.scratch(
        size,
        size,
        gpu.gpuContext.defaultDepthStencilFormat,
        1,
      ),
      multisampled: multisample
          ? (
              samples: device.scratch(size, size, format, 4),
              depth: device.scratch(
                size,
                size,
                gpu.gpuContext.defaultDepthStencilFormat,
                4,
              ),
            )
          : null,
    );
    const plain = gpu.PixelFormat.r8g8b8a8UNormInt;
    final commands = gpu.gpuContext.createCommandBuffer();
    buffers.add(commands);
    switch (_warmed++) {
      case 0:
        _castPass(p, target(_heights).begin(commands))
          ..bindVertexBuffer(p.nothing)
          ..bindUniform(p.castInfo, host.emplace(_infoBytes))
          ..draw(3);
      case 1:
        _softPass(
            p,
            PassTarget(target(plain).texture).begin(commands),
            device.sprites.blank,
            device.sprites.blank,
          )
          ..bindUniform(p.softenInfo, host.emplace(_infoBytes))
          ..draw(3);
      case 2:
        layGround(
          device,
          target(device.color).begin(commands, multisample: multisample),
        );
      case 3:
        final pass =
            target(device.color).begin(commands, multisample: multisample)
              ..bindPipeline(p.city)
              ..setCullMode(gpu.CullMode.backFace)
              ..setWindingOrder(gpu.WindingOrder.clockwise)
              ..setColorBlendEnable(true)
              ..setColorBlendEquation(overBlend)
              ..setDepthWriteEnable(true)
              ..setDepthCompareOperation(gpu.CompareFunction.lessEqual)
              ..setStencilConfig(gpu.StencilConfig())
              ..bindVertexBuffer(p.nothing)
              ..bindUniform(
                p.cityFrame,
                host.emplace(
                  ByteData(device.blocks.buildingBytes.lengthInBytes),
                ),
              );
        bindBuildings(device, pass);
        device.heights.bind(pass, p, host, null, null, city: true);
        pass.draw(3);
    }
  }

  /// Readies the light for frame [f], drawing the light map into [buffers]
  /// when it has to be made again. True when it is behind the tiles and
  /// waits its turn.
  @apart
  bool update(
    GpuDevice device,
    List<gpu.CommandBuffer> buffers,
    RenderFrame f,
    Float64List clip,
  ) {
    final RenderFrame(:view, :sheet, :origin) = f;
    final look = sheet.look!;
    _world = view.worldSize;
    _originX = origin.dx;
    _originY = origin.dy;
    _perMetre = perMetreAt(view);

    final span = 1000 / _world;
    final half =
        math.pow(2, (math.log(span) / math.ln2 * 2).ceil() / 2) as double;
    double snap(double v, [double step = 0.5]) =>
        (v / step / half).roundToDouble() * step * half;
    final turn = view.bearing * math.pi / 180;
    final ahead = math.sin(view.pitch * math.pi / 180);
    final fx = math.sin(turn) * ahead, fy = -math.cos(turn) * ahead;
    _half = half;
    _nearX = snap(view.centerX + fx * half * 0.35);
    _nearY = snap(view.centerY + fy * half * 0.35);
    _farX = snap(view.centerX + fx * half * _farther * 0.75, 1);
    _farY = snap(view.centerY + fy * half * _farther * 0.75, 1);

    final (sx, sy, sz) = sheet.light.direction(view.bearing);
    final length = math.sqrt(sx * sx + sy * sy + sz * sz);
    final sun = (sx / length, sy / length, sz / length);

    final layers = [
      for (final e in sheet.extrusions)
        if (f.looksAfter(e) && f.shows(e)) e,
    ];
    final tiles = <TileDraw>{
      for (final e in layers)
        for (final source in [f.ideal, f.fallback, f.farBuildings?.tiles])
          if (source != null)
            for (final d in source[sheet.buckets[e.bucket].source])
              if (d.tile.extrusions.isNotEmpty &&
                  _reaches(d) &&
                  device.drawn(d) != null)
                d,
    };
    _mapped = casts && width > 0 && tiles.isNotEmpty;
    _idle = _mapped ? 0 : _idle + 1;
    if (!casts || _idle > 60) _letGo();
    if (_mapped) {
      final place = Object.hash(_half, _nearX, _nearY, _farX, _farY, sun);
      final held = {for (final d in tiles) d.tile};
      final rising = {
        for (final d in tiles)
          if (d.sunk > 0) d.tile,
      };
      if (place != _place0 ||
          ((!_held.containsAll(held) || !_rising.containsAll(rising)) &&
              _clock.elapsedMilliseconds > remakesMs)) {
        _place0 = place;
        _held = held;
        _rising = rising;
        _clock
          ..reset()
          ..start();
        if (const bool.fromEnvironment('VMAP_LIGHT_LOG')) {
          // ignore: avoid_print
          print('light map ${made + 1} from ${tiles.length} tiles');
        }
        made++;
        _make(device, buffers, layers, tiles, sun);
      }
    }
    // The light map holds the buildings at their full height, so the shade of
    // those that rise comes in as they near it.
    final sunk = _mapped ? _sunk(tiles) : 0.0;
    if (sunk != null) _waits = 1 - (1 - sunk) * (1 - sunk);
    _write(look, sun, f, clip);
    return _mapped && !_held.containsAll({for (final d in tiles) d.tile});
  }

  /// How far the buildings that rose as the light map was made are still
  /// sunk, in their own tiles or those of [tiles] that took their place, or
  /// null when all have left before the map was made again.
  double? _sunk(Set<TileDraw> tiles) {
    if (_rising.isEmpty) return 0;
    double? most;
    for (final d in tiles) {
      if (_rising.contains(d.tile) ||
          !_held.contains(d.tile) &&
              _rising.any((t) => t.id.overlaps(d.tile.id))) {
        most = math.max(most ?? 0, d.sunk);
      }
    }
    return most;
  }

  /// Lets go of the light map for a frame it does not light: one on the
  /// globe, or of a style without a look.
  void rest() {
    _mapped = false;
    _letGo();
  }

  void _letGo() {
    if (_cast == null) return;
    _letGoMaking();
    final drop = [_cast!.texture, _soft!.texture, ?_depth];
    _cast = _soft = null;
    _depth = null;
    gpu.forgetFramebuffers(drop: drop);
    _place0 = null;
    _held = _rising = const {};
  }

  /// Lets go of what only making the maps takes. On native the depth stays
  /// as long as [_cast], whose framebuffer Impeller keeps with it on Vulkan.
  void _letGoMaking() {
    _made?.cancel();
    _made = null;
    final drop = [?_top?.texture, if (kIsWeb) ?_depth];
    _top = null;
    if (kIsWeb) _depth = null;
    if (drop.isNotEmpty) gpu.forgetFramebuffers(drop: drop);
  }

  /// Whether the light map's textures are there.
  bool get hasMaps => _cast != null;

  /// Whether what the light map is made with is there.
  bool get hasMaking => _top != null;

  /// Whether [d]'s buildings or their shadows reach into the far map.
  bool _reaches(TileDraw d) {
    final span = _half * _farther;
    final left = ((d.left + _originX) / _world - _farX) / span;
    final top = ((d.top + _originY) / _world - _farY) / span;
    final size = d.size / _world / span;
    return left < 1.1 && top < 1.1 && left + size > -1.1 && top + size > -1.1;
  }

  PassTarget _heightMap(GpuDevice device) => PassTarget.asking(
    _texture(width, width ~/ 2, _heights),
    depth: () => _depth ??= device.scratch(
      width,
      width ~/ 2,
      gpu.gpuContext.defaultDepthStencilFormat,
      1,
    ),
    multisampled: () => null,
  );

  static gpu.Texture _texture(int width, int height, gpu.PixelFormat format) =>
      makeTexture(gpu.StorageMode.devicePrivate, width, height, format: format);

  @apart
  void _make(
    GpuDevice device,
    List<gpu.CommandBuffer> buffers,
    List<ExtrusionLayer> layers,
    Set<TileDraw> tiles,
    (double, double, double) sun,
  ) {
    _cast ??= _heightMap(device);
    _top ??= _heightMap(device);
    _soft ??= PassTarget(
      _texture(_softWidth, _softWidth, gpu.PixelFormat.r8g8b8a8UNormInt),
    );
    _made?.cancel();
    _made = Timer(_lingers, _letGoMaking);
    _drawHeights(device, buffers, layers, tiles, _cast!, sun);
    _drawHeights(device, buffers, layers, tiles, _top!, null);
    _soften(device, buffers, sun);
  }

  /// Draws how high the buildings of [tiles] stand into [into], near and far,
  /// as [sun] sees them or without it from straight above.
  void _drawHeights(
    GpuDevice device,
    List<gpu.CommandBuffer> buffers,
    List<ExtrusionLayer> layers,
    Set<TileDraw> tiles,
    PassTarget into,
    (double, double, double)? sun,
  ) {
    final GpuDevice(pipelines: p, :host) = device;
    final commands = gpu.gpuContext.createCommandBuffer();
    buffers.add(commands);
    final pass = _castPass(p, into.begin(commands));
    final buckets = {for (final l in layers) l.bucket};
    const side = width ~/ 2;
    for (final far in const [false, true]) {
      final span = far ? _half * _farther : _half;
      final cx = far ? _farX : _nearX, cy = far ? _farY : _nearY;
      final x = far ? side : 0;
      pass
        ..setViewport(gpu.Viewport(x: x, y: 0, width: side, height: side))
        ..setScissor(gpu.Scissor(x: x, y: 0, width: side, height: side));
      for (final d in tiles) {
        final unit = d.size / tileExtent / _world / span;
        final left = ((d.left + _originX) / _world - cx) / span;
        final top = ((d.top + _originY) / _world - cy) / span;
        final size = d.size / _world / span;
        if (left > 1.6 ||
            top > 1.6 ||
            left + size < -1.6 ||
            top + size < -1.6) {
          continue;
        }
        _info
          ..[0] = left
          ..[1] = top
          ..[2] = unit
          ..[3] = _perMetre / _world / span
          ..[4] = sun == null ? 0 : sun.$1 / sun.$3
          ..[5] = sun == null ? 0 : sun.$2 / sun.$3
          ..[6] = d.sunk > 0 ? 1 : 0
          ..[7] = 0;
        final data = device.drawn(d);
        if (data == null) continue;
        _sight.onto(
          left: left,
          top: top,
          unit: unit,
          leanX: -_info[4] * _info[3],
          leanY: -_info[5] * _info[3],
        );
        var bound = false;
        for (final b in data.buildings) {
          final e = b.extrusion;
          if (!buckets.contains(e.bucket)) continue;
          _parts.look(e, _sight);
          if (_parts.runs.isEmpty) continue;
          if (!bound) {
            bound = true;
            pass.bindUniform(p.castInfo, host.emplace(_infoBytes));
          }
          b.draw(pass, data, _parts);
        }
      }
    }
  }

  final PartSight _sight = PartSight();
  final PartsInView _parts = PartsInView();

  static gpu.RenderPass _castPass(GpuPipelines p, gpu.RenderPass pass) => pass
    ..bindPipeline(p.cast)
    ..setCullMode(gpu.CullMode.none)
    ..setColorBlendEnable(false)
    ..setDepthWriteEnable(true)
    ..setDepthCompareOperation(gpu.CompareFunction.lessEqual)
    ..setStencilConfig(gpu.StencilConfig());

  static gpu.RenderPass _softPass(
    GpuPipelines p,
    gpu.RenderPass pass,
    gpu.Texture cast,
    gpu.Texture top,
  ) => pass
    ..bindPipeline(p.soften)
    ..setCullMode(gpu.CullMode.none)
    ..setColorBlendEnable(false)
    ..bindVertexBuffer(
      gpu.BufferView(p.screen, offsetInBytes: 0, lengthInBytes: 48),
    )
    ..bindTexture(p.softenCast, cast, sampler: _nearest)
    ..bindTexture(p.softenTop, top, sampler: _nearest);

  @apart
  void _soften(
    GpuDevice device,
    List<gpu.CommandBuffer> buffers,
    (double, double, double) sun,
  ) {
    final GpuDevice(pipelines: p, :host) = device;
    final commands = gpu.gpuContext.createCommandBuffer();
    buffers.add(commands);
    final cast = _cast!.texture, top = _top!.texture;
    final pass = _softPass(p, _soft!.begin(commands), cast, top);
    const quarter = _softWidth ~/ 2;
    for (var q = 0; q < 4; q++) {
      final far = q.isOdd, low = q >= 2;
      final span = far ? _half * _farther : _half;
      final x = far ? quarter : 0, y = low ? quarter : 0;
      _info
        ..[0] = !low
            ? 0
            : _rising.isEmpty
            ? 1
            : 2
        ..[1] = _perMetre / _world / span * (width / 4)
        ..[2] = width.toDouble()
        ..[3] = 0.045 / sun.$3
        ..[4] = far ? 0.5 : 0
        ..[5] = 0
        ..[6] = 0.5
        ..[7] = 1;
      pass
        ..bindTexture(p.softenCast, low ? cast : top, sampler: _nearest)
        ..setViewport(gpu.Viewport(x: x, y: y, width: quarter, height: quarter))
        ..setScissor(gpu.Scissor(x: x, y: y, width: quarter, height: quarter))
        ..bindUniform(p.softenInfo, host.emplace(_infoBytes))
        ..draw(6);
    }
  }

  @apart
  void _write(
    MapLook look,
    (double, double, double) sun,
    RenderFrame f,
    Float64List clip,
  ) {
    final view = f.view;
    final haze = Rgba.of(f.sheet.sky!.fogColor(f.context)) ?? look.shade;
    final metre = _perMetre / _world / _half;
    final hazy = _hazy = ((view.pitch - 20) / 25).clamp(0.0, 1.0);
    final risen = f.standing * f.standing * f.shown;
    _look.setAll(0, [
      sun.$1, sun.$2, sun.$3, look.shadow * risen, //
      ...look.sun, metre,
      ...look.sky, look.occlusion * risen,
      ...look.bounce, _waits,
      haze.r, haze.g, haze.b, look.haze * hazy,
      look.hazeFrom, look.hazeTo, 1 / 900,
      (f.farBuildings?.reach.distance ?? 0) / view.cameraToCenterDistance,
      1 / _farther,
      (_nearX - _farX) / (_half * _farther),
      (_nearY - _farY) / (_half * _farther),
      width.toDouble(),
      ...look.window, look.windows,
      look.shade.r, look.shade.g, look.shade.b, _mapped ? 1 : 0,
    ]);
    // The clip space of ground at height zero is a 3 by 3 matrix, which
    // turned round takes the screen to the ground.
    final a = clip[0], b = clip[4], c = clip[12];
    final d = clip[1], e = clip[5], g = clip[13];
    final h = clip[3], i = clip[7], j = clip[15];
    final det = a * (e * j - g * i) - b * (d * j - g * h) + c * (d * i - e * h);
    final x = [e * j - g * i, c * i - b * j, b * g - c * e];
    final y = [g * h - d * j, a * j - c * h, c * d - a * g];
    final w = [d * i - e * h, b * h - a * i, a * e - b * d];
    final perPixel = 1 / _world / _half;
    final offX = (_originX / _world - _nearX) / _half;
    final offY = (_originY / _world - _nearY) / _half;
    for (var k = 0; k < 3; k++) {
      _screen
        ..[k] = (x[k] * perPixel + w[k] * offX) / det
        ..[4 + k] = (y[k] * perPixel + w[k] * offY) / det
        ..[8 + k] = w[k] / det;
    }
  }

  void _bindMaps(
    GpuDevice device,
    gpu.RenderPass pass, {
    required gpu.UniformSlot look,
    required gpu.UniformSlot soft,
    gpu.UniformSlot? cast,
  }) {
    final blank = device.sprites.blank;
    pass
      ..bindUniform(look, device.host.emplace(_lookBytes))
      ..bindTexture(soft, _soft?.texture ?? blank, sampler: _linear);
    if (cast != null) {
      pass.bindTexture(cast, _cast?.texture ?? blank, sampler: _nearest);
    }
  }

  /// Lays shadows, occlusion and haze over the flat ground drawn in [pass].
  @apart
  void layGround(GpuDevice device, gpu.RenderPass pass) {
    final p = device.pipelines;
    pass
      ..clearBindings()
      ..bindPipeline(p.light)
      ..setCullMode(gpu.CullMode.none)
      ..setDepthWriteEnable(false)
      ..setDepthCompareOperation(gpu.CompareFunction.always)
      ..setStencilConfig(gpu.StencilConfig())
      ..setColorBlendEnable(true)
      ..setColorBlendEquation(overBlend)
      ..bindVertexBuffer(
        gpu.BufferView(p.screen, offsetInBytes: 0, lengthInBytes: 48),
      )
      ..bindUniform(p.lightScreen, device.host.emplace(_screenBytes));
    _bindMaps(device, pass, look: p.lightLook, soft: p.lightSoft);
    pass
      ..draw(6)
      ..clearBindings();
  }

  void bindBuildings(GpuDevice device, gpu.RenderPass pass) => _bindMaps(
    device,
    pass,
    look: device.pipelines.cityLook,
    soft: device.pipelines.citySoft,
    cast: device.pipelines.cityCast,
  );

  /// Writes where [d] lies in the near light map to [out] from [at].
  void place(TileDraw d, Float32List out, int at) {
    final unit = d.size / tileExtent;
    out
      ..[at] = ((d.left + _originX) / _world - _nearX) / _half
      ..[at + 1] = ((d.top + _originY) / _world - _nearY) / _half
      ..[at + 2] = unit / _world / _half
      ..[at + 3] = unit / _perMetre;
  }
}
