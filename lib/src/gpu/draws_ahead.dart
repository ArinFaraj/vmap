import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;

import '../apart.dart';
import '../camera/view.dart';
import '../render/map_renderer.dart';
import '../style/raster_style.dart';
import '../style/style_model.dart';
import 'city_light.dart';
import 'gpu_device.dart';
import 'gpu_map_pass.dart';
import 'gpu_shim/gpu.dart' as gpu;
import 'make_texture.dart';
import 'pass_target.dart';
import 'sdf_text_gpu.dart';

/// What a pipeline is drawn with besides its shaders: a GPU compiles a
/// pipeline anew for each.
class _State {
  const _State(
    this.name, {
    this.blend,
    this.writes = false,
    this.depth = gpu.CompareFunction.always,
    this.back = false,
    this.lines = false,
    this.winding = gpu.WindingOrder.clockwise,
    this.stencil,
  });

  final String name;
  final gpu.ColorBlendEquation? blend;

  /// Whether depth is written, and against what it is tested.
  final bool writes;
  final gpu.CompareFunction depth;

  /// Whether what faces away is left out.
  final bool back;
  final bool lines;
  final gpu.WindingOrder winding;
  final gpu.StencilConfig? stencil;

  void set(gpu.RenderPass pass) => pass
    ..setPrimitiveType(
      lines ? gpu.PrimitiveType.line : gpu.PrimitiveType.triangle,
    )
    ..setCullMode(back ? gpu.CullMode.backFace : gpu.CullMode.none)
    ..setWindingOrder(winding)
    ..setDepthWriteEnable(writes)
    ..setDepthCompareOperation(depth)
    ..setColorBlendEnable(blend != null)
    ..setColorBlendEquation(blend ?? overBlend)
    ..setStencilConfig(stencil ?? gpu.StencilConfig());
}

enum _Shader {
  mark,
  flat,
  flatStrokes,
  flatPlaces,
  wide,
  plainStrokes,
  plainPlaces,
  text,
  textApart,
  buildings,
  city,
  stand,
  cast,
  unlight,
  soften,
  composite,
  light,
  ground,
  hillshade,
  globe,
  globeGround,
  sky,
  air,
  fog,
  heat,
  beam,
}

typedef _Draw = ({_Shader shader, _State state, bool sampled});

/// Draws nothing in every state the frames of a style draw in, ahead of the
/// first frame that does. A GPU compiles a pipeline the first time it is drawn
/// with in a new state, and that frame waits for it: some 15 ms each on a
/// phone, for as many as fifteen at once when the map lies down flat. It is
/// done while the map stands still, where nobody sees a frame wait.
class DrawsAhead {
  DrawsAhead(this._device, this._text, this._city);

  final GpuDevice _device;
  final SdfTextGpu _text;
  final CityLight _city;

  final Set<(_Shader, String, bool)> _done = {};
  List<_Draw> _left = const [];
  int _at = 0;
  Object? _for;

  /// Whether something is left to draw.
  bool get pending => _at < _left.length && !_waits;

  /// Leaves it out where each map lives for one picture, as in MapLibre's render
  /// tests, whose thousands of maps would each compile all that others did.
  static bool debugLeaveOut = false;
  bool _waits = false;

  /// How long until the next may be drawn.
  Duration get pause {
    final now = _clock.elapsed;
    return _next > now ? _next - now : Duration.zero;
  }

  /// Whether what a style's own light draws with has been drawn with.
  bool get lit => _done.any((d) => d.$1 == _Shader.city) && _at == _left.length;

  PassTarget? _target;
  MapView? _view;
  int _moving = 0;

  /// How many frames go by between two draws while tiles and labels fade in, and
  /// while the map moves if a draw takes no time, as when the driver has kept
  /// what it compiled. Where it does take time a moving map waits for a rest.
  static const _between = 8;

  static const _most = Duration(milliseconds: 3);

  /// What took long is followed by a pause as long, so that an app that just
  /// opened still answers a finger.
  final Stopwatch _clock = Stopwatch()..start();
  Duration _next = Duration.zero, _took = Duration.zero;

  /// In a browser making a pipeline only starts its shaders compiling. Those
  /// of a style's own light get a while to finish, so that no frame waits.
  final Stopwatch _compiling = Stopwatch();
  static const _compiles = Duration(milliseconds: 600);

  /// Draws what is next into [buffers] for frame [f], whose passes are
  /// multisampled with [sampled] and could be with [multisamples].
  ///
  /// It has a small target of its own, but for samples on OpenGL ES, where
  /// Android's emulator can give a renderbuffer the size of another: [into],
  /// which the frame clears and draws into after. While the map is [changing],
  /// as when tiles fade in, few frames do.
  @apart
  void draw(
    List<gpu.CommandBuffer> buffers,
    RenderFrame f, {
    required bool sampled,
    required bool multisamples,
    required PassTarget into,
    required bool changing,
  }) {
    if (debugLeaveOut) return;
    _list(f, sampled: sampled, multisamples: multisamples);
    if (_at == _left.length) {
      _target = null;
      return;
    }
    final still = _still(f.view);
    final calm = still && !changing;
    if (!still && _took > _most) return;
    if (!calm && ++_moving < _between) return;
    final start = _clock.elapsed;
    if (start < _next) return;
    _moving = 0;
    do {
      final next = _left[_at];
      if (kIsWeb && _lights.contains(next.shader)) {
        if (!_compiling.isRunning) {
          _device.pipelines.makeLight();
          _compiling.start();
        }
        _waits = _compiling.elapsed < _compiles;
        if (_waits) return;
      }
      _at++;
      _done.add(_keyOf(next));
      _drawOne(buffers, next, into);
      // On OpenGL ES another thread compiles, and says nothing of how long.
    } while (calm && pending && !_apart && _clock.elapsed - start < _most);
    _took = _clock.elapsed - start;
    if (_took > _most) _next = _clock.elapsed + _took;
  }

  bool get _apart =>
      GpuDevice.gles || kIsWeb && _lights.contains(_left[_at].shader);

  static const _lights = {
    _Shader.cast,
    _Shader.unlight,
    _Shader.soften,
    _Shader.light,
    _Shader.city,
  };

  static (_Shader, String, bool) _keyOf(_Draw d) =>
      (d.shader, d.state.name, d.sampled);

  bool _still(MapView view) {
    final last = _view;
    _view = view;
    return last == null || last.sameCamera(view);
  }

  /// Lists what frames of [f]'s style draw with, those like [f] first.
  void _list(
    RenderFrame f, {
    required bool sampled,
    required bool multisamples,
  }) {
    final sheet = f.sheet;
    final look = sheet.look;
    final city = sheet.extrusions.any(f.looksAfter);
    final needs = (
      sheet,
      f.labelsVisible && _text.ready,
      _device.drawsWide,
      sampled,
      multisamples,
      (f.spotlight?.ground?.a ?? 0) > 0,
    );
    if (needs == _for) return;
    _for = needs;
    final plainBuildings = sheet.extrusions.any((e) => !f.looksAfter(e));
    final globe = sheet.projection.globeAt(0) > 0;
    final terrain = sheet.terrain != null;
    final raised = globe || terrain;
    final hillshade = sheet.rasters.any((r) => r is HillshadeLayer);
    final heat = sheet.layers.any((l) => l is HeatmapLayer);
    final circles = sheet.layers.any((l) => l is CircleLayer);
    final raster = sheet.rasters.isNotEmpty;
    final kinds = multisamples && (raised || sheet.extrusions.isNotEmpty)
        ? [sampled, if (sampled || !GpuDevice.gles) !sampled]
        : [sampled];
    final draws = <_Draw>[], listed = {..._done};
    for (final sampled in kinds) {
      void add(_Shader shader, List<_State> states) {
        for (final state in states) {
          final draw = (shader: shader, state: state, sampled: sampled);
          if (listed.add(_keyOf(draw))) draws.add(draw);
        }
      }

      // WebGL has one program a pipeline, whatever its state.
      if (kIsWeb) {
        add(_Shader.mark, [_mark]);
        add(_Shader.flat, [_over]);
        add(_Shader.buildings, [_whole]);
        if (needs.$6) add(_Shader.beam, [_overBehind]);
        if (look == null) continue;
        add(_Shader.cast, [_over]);
        add(_Shader.soften, [_over]);
        add(_Shader.light, [_over]);
        add(_Shader.city, [_whole]);
        continue;
      }
      final standing = sampled || !multisamples;
      add(_Shader.mark, [_mark]);
      add(_Shader.plainStrokes, [_equal, _over]);
      add(_Shader.plainPlaces, [_equal, _over]);
      add(_Shader.flat, [_equal, _over]);
      if (raised) {
        add(_Shader.flatStrokes, [_equal, _over]);
        add(_Shader.flatPlaces, [_equal, _over]);
      }
      if (_device.drawsWide) add(_Shader.wide, [_equal, _over]);
      if (needs.$2) {
        add(_Shader.text, [_over]);
        if (!sampled) add(_Shader.textApart, [_over]);
      }
      add(_Shader.plainStrokes, [_equalLines]);
      add(_Shader.plainPlaces, [_equalLines]);
      if (city) {
        add(_Shader.city, [_whole, _hidden, _coloured]);
        if (sampled == kinds.first) {
          add(_Shader.cast, [_over]);
          add(_Shader.unlight, [_over]);
          add(_Shader.soften, [_over]);
        }
      }
      if (plainBuildings) add(_Shader.buildings, [_whole]);
      if (sheet.extrusions.isNotEmpty) add(_Shader.mark, [_unmark]);
      if (look != null) add(_Shader.light, [_over]);
      if (needs.$6) add(_Shader.beam, [_overBehind]);
      add(_Shader.composite, [_dim, _added, _over]);
      for (final shader in [
        if (city) _Shader.city,
        if (plainBuildings) _Shader.buildings,
      ]) {
        add(shader, [
          _hidden,
          _coloured,
          _wholeEqual,
          _hiddenEqual,
          _colouredEqual,
        ]);
      }
      if (sheet.extrusions.isNotEmpty) {
        add(_Shader.stand, [_stands, _standsEqual]);
        add(_Shader.composite, [_overStanding]);
      }
      add(_Shader.flat, [_equalLines]);
      if (raised) {
        add(_Shader.flatStrokes, [_equalLines]);
        add(_Shader.flatPlaces, [_equalLines]);
      }
      if (heat) add(_Shader.heat, [_over]);
      if (sheet.sky != null && look == null) {
        add(_Shader.fog, [_overBehind, if (globe) _over]);
      }
      if (raised && !sampled) add(_Shader.mark, [_clear]);
      if (!sampled && (raised || raster)) add(_Shader.ground, [_over]);
      if (hillshade && !sampled) add(_Shader.hillshade, [_over]);
      if (standing && globe) {
        add(_Shader.globe, [_over]);
        if (sheet.sky != null) {
          add(_Shader.sky, [_over]);
          add(_Shader.air, [look == null ? _screened : _over]);
        }
        if (terrain) add(_Shader.globeGround, [_globeHills]);
      }
      if (standing && terrain) {
        add(_Shader.ground, [_hills, _unseenHills]);
        if (circles) add(_Shader.flat, [_overBehind]);
      }
    }
    _left = draws;
    _at = 0;
  }

  static final _over = _State('over', blend: overBlend);
  static final _overBehind = _State(
    'over behind',
    blend: overBlend,
    depth: gpu.CompareFunction.lessEqual,
  );
  static final _equal = _State(
    'equal',
    blend: overBlend,
    stencil: MapPass.equals,
  );
  static final _equalLines = _State(
    'equal lines',
    blend: overBlend,
    stencil: MapPass.equals,
    lines: true,
  );
  static final _mark = _State('mark', blend: overBlend, stencil: MapPass.marks);
  static final _unmark = _State(
    'unmark',
    blend: keepColour,
    stencil: MapPass.marks,
  );
  static final _clear = _State('clear', stencil: MapPass.marks);
  static final _dim = _State('dim', blend: dimBlend);
  static final _added = _State('added', blend: addBlend);
  static final _screened = _State('screened', blend: screenBlend);
  static final _overStanding = _State(
    'over standing',
    blend: overBlend,
    stencil: MapPass.whereStanding,
  );

  static _State _walls(
    String name,
    gpu.ColorBlendEquation blend, {
    bool writes = true,
    gpu.StencilConfig? stencil,
  }) => _State(
    name,
    blend: blend,
    writes: writes,
    depth: gpu.CompareFunction.lessEqual,
    back: true,
    stencil: stencil,
  );
  static final _whole = _walls('whole', overBlend);
  static final _wholeEqual = _walls(
    'whole equal',
    overBlend,
    stencil: MapPass.equals,
  );
  static final _hidden = _walls('hidden', keepColour);
  static final _hiddenEqual = _walls(
    'hidden equal',
    keepColour,
    stencil: MapPass.equals,
  );
  static final _coloured = _walls(
    'coloured',
    overBlend,
    writes: false,
    stencil: MapPass.once,
  );
  static final _colouredEqual = _walls(
    'coloured equal',
    overBlend,
    writes: false,
    stencil: MapPass.onceInMark,
  );
  static final _stands = _walls(
    'stands',
    keepColour,
    stencil: MapPass.standsAnywhere,
  );
  static final _standsEqual = _walls(
    'stands equal',
    keepColour,
    stencil: MapPass.standsInMark,
  );
  static const _hills = _State(
    'hills',
    writes: true,
    depth: gpu.CompareFunction.lessEqual,
  );
  static final _unseenHills = _State(
    'unseen hills',
    blend: keepColour,
    writes: true,
    depth: gpu.CompareFunction.lessEqual,
  );
  static final _globeHills = _State(
    'globe hills',
    blend: overBlend,
    writes: true,
    depth: gpu.CompareFunction.lessEqual,
    back: true,
    winding: gpu.WindingOrder.counterClockwise,
  );

  static const _side = 4;

  gpu.Texture _scratch(gpu.PixelFormat format, int samples) =>
      _device.scratch(_side, _side, format, samples);

  gpu.Texture _texture() => makeTexture(
    gpu.StorageMode.devicePrivate,
    _side,
    _side,
    format: _device.color,
  );

  PassTarget _makeTarget() {
    final deep = gpu.gpuContext.defaultDepthStencilFormat;
    final depth = _scratch(deep, 1);
    late final sampled = (
      samples: _scratch(_device.color, 4),
      depth: _scratch(deep, 4),
    );
    return PassTarget.asking(
      _texture(),
      depth: () => depth,
      multisampled: () => sampled,
    );
  }

  void _drawOne(List<gpu.CommandBuffer> buffers, _Draw draw, PassTarget into) {
    if (draw.shader case _Shader.cast || _Shader.unlight || _Shader.soften) {
      _city.drawNothing(
        _device,
        buffers,
        draw.shader.index - _Shader.cast.index,
      );
      return;
    }
    final commands = gpu.gpuContext.createCommandBuffer();
    buffers.add(commands);
    final text = draw.shader == _Shader.text;
    final apart = draw.shader == _Shader.textApart;
    final target = apart
        ? PassTarget(_texture())
        : draw.sampled && GpuDevice.gles
        ? into
        : _target ??= _makeTarget();
    final pass = target.begin(commands, multisample: draw.sampled);
    if (!text && !apart) _bind(pass, draw.shader);
    draw.state.set(pass);
    if (text || apart) {
      _text.drawNothing(pass);
    } else {
      pass.draw(draw.state.lines ? 2 : 3);
    }
    pass.setPrimitiveType(gpu.PrimitiveType.triangle);
  }

  /// Binds [shader] with every slot it reads, as Vulkan leaves a draw that
  /// reads an unbound one undefined.
  void _bind(gpu.RenderPass pass, _Shader shader) {
    final GpuDevice(pipelines: p, :host, :sprites, :heights, :paints) = _device;
    final blank = sprites.blank;
    late final zeros = host.emplace(ByteData(paints.slotBytes.lengthInBytes));
    final pipeline = switch (shader) {
      _Shader.mark => p.stencil,
      _Shader.flat => p.flat,
      _Shader.wide => p.flatWide,
      _Shader.flatStrokes => p.flatStrokes,
      _Shader.flatPlaces => p.flatPlaces,
      _Shader.plainStrokes => p.plainStrokes,
      _Shader.plainPlaces => p.plainPlaces,
      _Shader.buildings => p.buildings,
      _Shader.city => p.city,
      _Shader.stand => p.stand,
      _Shader.composite => p.composite,
      _Shader.light => p.light,
      _Shader.ground => p.ground,
      _Shader.hillshade => p.hillshade,
      _Shader.globe => p.globe,
      _Shader.globeGround => p.globeGround,
      _Shader.sky => p.globeSky,
      _Shader.air => p.air,
      _Shader.fog => p.fog,
      _Shader.heat => p.heat,
      _Shader.beam => p.beam,
      _ => throw StateError('$shader binds its own'),
    };
    pass
      ..bindPipeline(pipeline)
      ..bindVertexBuffer(p.nothing);
    switch (shader) {
      case _Shader.mark:
        pass.bindUniform(p.stencilFrame, zeros);
      case _Shader.flat ||
          _Shader.wide ||
          _Shader.flatStrokes ||
          _Shader.flatPlaces:
        sprites.bind(pass, p, host);
        heights.bind(pass, p, host, null, null, flat: true);
        pass
          ..bindUniform(p.flatFrame, zeros)
          ..bindUniform(p.flatSlots, zeros);
      case _Shader.plainStrokes || _Shader.plainPlaces:
        pass
          ..bindUniform(p.plainFrame, zeros)
          ..bindUniform(p.plainSlots, zeros);
      case _Shader.buildings:
        pass
          ..bindUniform(p.buildingFrame, zeros)
          ..bindUniform(p.buildingPatterns, zeros)
          ..bindUniform(p.buildingSpot, zeros);
        sprites.bindBuildings(pass, p, host);
        heights.bind(pass, p, host, null, null);
      case _Shader.city:
        pass
          ..bindUniform(p.cityFrame, zeros)
          ..bindUniform(p.citySpot, zeros);
        _city.bindBuildings(_device, pass);
        heights.bind(pass, p, host, null, null, city: true);
      case _Shader.stand:
        pass
          ..bindUniform(p.standFrame, zeros)
          ..bindUniform(p.standSpot, zeros);
        heights.bind(pass, p, host, null, null, stand: true);
      case _Shader.composite:
        pass
          ..bindUniform(p.compositeInfo, zeros)
          ..bindTexture(p.compositeLayer, blank);
      case _Shader.light:
        _city.bindGround(_device, pass);
      case _Shader.ground || _Shader.hillshade:
        pass
          ..bindUniform(p.groundFrame, zeros)
          ..bindUniform(p.groundDem, zeros)
          ..bindTexture(p.groundHeights, blank);
        if (shader == _Shader.ground) {
          pass.bindTexture(p.groundDrape, blank);
        } else {
          pass
            ..bindUniform(p.hillshadeInfo, zeros)
            ..bindTexture(p.hillshadeSlopes, blank);
        }
      case _Shader.globe:
        pass
          ..bindUniform(p.globeFrame, zeros)
          ..bindTexture(p.globeDrape, blank);
      case _Shader.globeGround:
        pass
          ..bindUniform(p.globeGroundFrame, zeros)
          ..bindUniform(p.globeGroundDem, zeros)
          ..bindUniform(p.globeGroundFog, zeros)
          ..bindTexture(p.globeGroundHeights, blank)
          ..bindTexture(p.globeGroundDrape, blank);
      case _Shader.sky:
        pass
          ..bindUniform(p.skyPlace, zeros)
          ..bindUniform(p.globeSkyInfo, zeros);
      case _Shader.air:
        pass.bindUniform(p.airInfo, zeros);
      case _Shader.fog:
        pass
          ..bindUniform(p.fogPlace, zeros)
          ..bindUniform(p.fogInfo, zeros);
      case _Shader.heat:
        pass
          ..bindUniform(p.heatInfo, zeros)
          ..bindTexture(p.heatDensity, blank)
          ..bindTexture(p.heatRamp, blank);
      case _Shader.beam:
        pass.bindUniform(p.beamInfo, zeros);
      case _:
    }
  }
}
