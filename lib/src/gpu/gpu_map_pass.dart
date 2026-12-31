import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Offset;

import 'package:flutter/foundation.dart' show kIsWeb;

import '../apart.dart';
import '../camera/globe.dart';
import '../terrain/terrain.dart' show perMetreAt;
import '../camera/view.dart';
import '../render/custom_layer.dart';
import '../render/map_renderer.dart';
import '../render/pattern_growth.dart';
import '../style/expr.dart';
import '../style/look.dart';
import '../style/style_model.dart';
import '../tiles/built_tile.dart';
import '../tiles/gpu_stream.dart';
import '../tiles/tiles.dart';
import 'city_light.dart';
import 'gpu_buffers.dart';
import 'gpu_device.dart';
import 'gpu_pipelines.dart' show GpuPipelines;
import 'gpu_shim/gpu.dart' as gpu;
import 'ground_fog.dart';
import 'gpu_uniforms.dart' show FillEdges, FrameBlocks;
import 'parts_in_view.dart';

/// Where the sky goes over raised ground.
enum SkyFill {
  /// Where nothing is drawn yet.
  empty,

  /// Over ground past the edge of the globe.
  past;

  /// `sky.vert`'s place.
  Float32List get _place => Float32List.fromList(
    this == empty ? const [1, 0, 0, 0] : const [0, 1, 0, 0],
  );
}

/// One frame's render pass: the style's runs in order, then the buildings.
class MapPass {
  /// Draws [frame] through [clip] into [renderPass]: [frame]'s tiles, or
  /// [fallback], [ideal] and [far] in their place.
  MapPass(
    this._device,
    this.renderPass,
    this._frame,
    this._clip, {
    List<List<TileDraw>>? fallback,
    List<List<TileDraw>>? ideal,
    List<List<TileDraw>>? far,
    this.sampled = false,
  }) : _fallback = fallback ?? _frame.fallback,
       _ideal = ideal ?? _frame.ideal,
       _far = far ?? _frame.farBuildings?.tiles;

  /// [frame] as it was before the tiles now fading in joined it.
  MapPass.before(
    GpuDevice device,
    gpu.RenderPass renderPass,
    RenderFrame frame,
    Float64List clip,
    TilesBefore before, {
    bool sampled = false,
  }) : this(
         device,
         renderPass,
         frame,
         clip,
         fallback: before.fallback,
         ideal: before.ideal,
         far: before.far,
         sampled: sampled,
       );

  final GpuDevice _device;
  final gpu.RenderPass renderPass;
  final RenderFrame _frame;
  final Float64List _clip;

  /// Whether the pass is multisampled, which smooths a fill's edges. The
  /// outlines that do so otherwise, one more draw for every layer of fills
  /// in every tile, are left out then.
  final bool sampled;

  MapView get _view => _frame.view;
  StyleSheet get _sheet => _frame.sheet;
  EvalContext get _context => _frame.context;
  double get _styleZoom => _frame.styleZoom;

  /// A heatmap's ramp row and opacity, as heat.frag takes them.
  static final Float32List _heatValues = Float32List(4);
  static final Float32List _square = Float32List(12);
  static final ByteData _squareBytes = ByteData.sublistView(_square);
  static final ByteData _heatBytes = ByteData.sublistView(_heatValues);

  /// Per source, the tiles standing in for missing ones and the tiles
  /// wanted, both indexed by the style's sources.
  final List<List<TileDraw>> _fallback, _ideal;

  /// [_fallback] by source, the coarsest stand-in first.
  late final List<List<TileDraw>> _coarseFirst = [
    for (final tiles in _fallback)
      tiles.length < 2
          ? tiles
          : (tiles.toList()..sort((a, b) => b.size.compareTo(a.size))),
  ];

  /// Per source, the tiles drawn for their buildings alone, or null.
  final List<List<TileDraw>>? _far;

  /// The globe the tiles are laid on, or null on the flat map and in the
  /// drape's slots.
  Globe? globe;

  /// The style's own light on buildings, or null for MapLibre's.
  CityLight? city;

  /// The source whose tiles' numbers are in the stencil, or -1.
  int _marked = -1;

  /// About what the vertices drawn so far hand on, in bytes.
  double bytes = 0;

  /// What those of the raised ground under it all do.
  double groundBytes = 0;

  /// About what drawing layers [from] to [to] of [source] would add to
  /// [bytes].
  double bytesOf(int source, int from, int to) {
    if (source < 0 || source >= _ideal.length) return 0;
    var sum = 0.0;
    for (final d in _ideal[source]) {
      sum += tileBytes(_sheet, d, _styleZoom, from, to, plain: _apartPlain);
    }
    for (final d in _fallback[source]) {
      sum += tileBytes(_sheet, d, _styleZoom, from, to, plain: _apartPlain);
    }
    return sum;
  }

  /// About what the vertices of layers [from] to [to] of [d] hand on.
  static double tileBytes(
    StyleSheet sheet,
    TileDraw d,
    double styleZoom,
    int from,
    int to, {
    required bool plain,
  }) {
    final stream = switch (d.tile.rendererData) {
      final TileGpu data when data.groundReady => data.stream,
      _ => null,
    };
    if (stream == null) return 0;
    final layerFirst = stream.layerFirst;
    var bytes = 0;
    void add(int first, int end, int sign) {
      final slim = plain ? stream.slimIn(first, end) : 0;
      bytes +=
          sign *
          ((end - first - slim) * GpuDevice.flatVertexBytes +
              slim * GpuDevice.plainVertexBytes);
    }

    add(layerFirst[from], layerFirst[to], 1);
    for (final layer in stream.heavyLayers) {
      if (layer < from || layer >= to) continue;
      if (sheet.layers[layer].showsAt(d.gate(styleZoom))) continue;
      add(layerFirst[layer], layerFirst[layer + 1], -1);
    }
    return bytes * stream.verticesPerIndex;
  }

  /// About what drawing [layer]'s buildings once would add to [bytes].
  double bytesOfBuildings(ExtrusionLayer layer) =>
      _bytesOfThose(layer, (d) => true);

  /// How much more those cost that [drawBuildings] draws twice.
  double bytesAgain(
    ExtrusionLayer layer,
    double opacity, {
    required bool whole,
  }) {
    if (!drawsTwice(layer, opacity, whole: whole)) return 0;
    final all = _allTwice(layer, opacity);
    return _bytesOfThose(layer, (d) => all || _come(layer, d) < 1);
  }

  double _bytesOfThose(ExtrusionLayer layer, bool Function(TileDraw d) those) {
    var bytes = 0.0;
    for (final sources in [_ideal, _fallback, ?_far]) {
      for (final d in sources.expand((tiles) => tiles)) {
        if (_stands(layer, d) && those(d)) bytes += _bytesIn(layer, d);
      }
    }
    return bytes;
  }

  int _wallBytes(ExtrusionLayer layer) => _cityOf(layer) == null
      ? GpuDevice.buildingVertexBytes
      : GpuDevice.cityVertexBytes;

  double _bytesIn(ExtrusionLayer layer, TileDraw d) {
    final data = _device.drawn(d);
    if (data == null) return 0;
    var vertices = 0;
    for (final b in data.buildings) {
      if (b.extrusion.bucket == layer.bucket) {
        vertices += _seenOf(layer, d, b).vertices;
      }
    }
    return vertices * _wallBytes(layer).toDouble();
  }

  static final PartSight _sight = PartSight();

  /// The parts of [b], the buildings of [layer] in [d], that are in view.
  PartsInView _seenOf(ExtrusionLayer layer, TileDraw d, BuildingGpu b) {
    final (mx, my) = _moved(layer);
    final left = d.left + mx, top = d.top + my, seen = b.seen;
    if (seen.foundFor(_device.heap.frame, left, top, d.size)) return seen;
    if (globe != null || _view.globe != null) return seen..all(b.extrusion);
    final unit = d.size / tileExtent, terrain = _frame.terrain;
    final (low, high) = terrain == null
        ? (0.0, 0.0)
        : _device.heights.feetOf(d.tile.id, terrain);
    _sight.through(
      _clip,
      left: left,
      top: top,
      scale: unit,
      perMetre: _perMetre,
      low: low,
      high: high,
      taller: 1 + (_frame.spotlight?.lift ?? 0).clamp(0, 1),
    );
    if (_frame.farBuildings?.reach.distance case final reach? when reach > 0) {
      final eye = _view.eye, origin = _frame.origin;
      _sight.within(
        (eye.x - origin.dx - left) / unit,
        (eye.y - origin.dy - top) / unit,
        reach / unit + _middlesOff,
      );
    }
    return seen..look(b.extrusion, _sight);
  }

  /// How far a building's middle may be written from where it is, in tile
  /// units.
  static const _middlesOff = 64;

  ExtrusionLayer? _movedLayer;
  late (double, double) _movedBy;
  (double, double) _moved(ExtrusionLayer layer) {
    if (identical(layer, _movedLayer)) return _movedBy;
    _movedLayer = layer;
    return _movedBy = layer.moved(_context, _view.bearing);
  }

  /// The tiles whose buildings are drawn, or null for all of them.
  Set<TileDraw>? only;

  /// The tiles that show [layer]'s buildings in parts that each hand on at
  /// most [room] bytes, where a tile alone does not, from the farthest to the
  /// nearest: what is in one part hides nothing of those after it.
  List<Set<TileDraw>> buildingParts(ExtrusionLayer layer, double room) {
    final tiles = [
      for (final sources in [_ideal, _fallback, ?_far])
        for (final d in sources.expand((tiles) => tiles))
          if (_stands(layer, d)) d,
    ]..sort((a, b) => b.size.compareTo(a.size));
    // A tile that stands in for others stays with them.
    final places = <List<TileDraw>>[];
    for (final d in tiles) {
      final over = places.where((place) => place.first.overlaps(d)).firstOrNull;
      over == null ? places.add([d]) : over.add(d);
    }
    places.sort((a, b) => _nearer(b.first, a.first));
    final parts = <Set<TileDraw>>[];
    var left = 0.0;
    for (final place in places) {
      final bytes = place.fold(0.0, (sum, d) => sum + _bytesIn(layer, d));
      if (parts.isEmpty || bytes > left) {
        parts.add({});
        left = room;
      }
      parts.last.addAll(place);
      left -= bytes;
    }
    return parts;
  }

  /// Below zero when nothing in [b] stands before what is in [a], above it
  /// the other way round, for tiles that do not overlap: of the four quarters
  /// of the smallest square of the world with both, the eye's comes first and
  /// the one across from it last.
  int _nearer(TileDraw a, TileDraw b) {
    final world = _view.worldSize, eye = _view.eye;
    final Offset(dx: ox, dy: oy) = _frame.origin;
    int across(double size) => (world / size).round();
    final least = math.min(across(a.size), across(b.size));
    for (var n = 1; n <= least; n *= 2) {
      final cell = world / n;
      int at(double v) => (v / cell).floor();
      final ax = at(a.left + a.size / 2 + ox), ay = at(a.top + a.size / 2 + oy);
      final bx = at(b.left + b.size / 2 + ox), by = at(b.top + b.size / 2 + oy);
      if (ax == bx && ay == by) continue;
      final ex = at(eye.x), ey = at(eye.y);
      final far = (ax - ex).abs() + (ay - ey).abs();
      final other = (bx - ex).abs() + (by - ey).abs();
      return far != other ? far - other : (ay != by ? ay - by : ax - bx);
    }
    return 0;
  }

  /// Draws add up, as a heatmap's density does.
  bool adding = false;

  /// Circles and heatmap points stand on the raised ground, depth tested
  /// against it, as MapLibre draws them over terrain instead of into the
  /// texture laid on it.
  bool raise = false;

  /// With true only the layers that stand on raised ground are drawn,
  /// circles and heatmaps; with false every layer but those.
  bool? standing;

  late final double _perMetre = perMetreAt(_view);

  bool _clips(int source) =>
      !adding && globe == null && _ideal[source].length < _drawnBit - 1;

  /// The stencil number of stand-in [index] of [source]'s, after its ideal
  /// tiles' own; 0, where no ideal tile is, when there are too many tiles
  /// for the stand-ins to have numbers of their own.
  @apart
  int _standInMark(int source, int index) {
    final ideal = _ideal[source].length;
    return ideal + _fallback[source].length < _drawnBit - 1
        ? ideal + 1 + index
        : 0;
  }

  /// Each tile writes its number over its square, and draws only where its
  /// number is: a tile's data runs a little past its square, and a
  /// translucent fill drawn twice there shows a seam. A tile standing in
  /// for missing ones writes its number over their squares alone, so a
  /// coarse one's water does not show through the gaps of the finer ones
  /// beside it, nor its buildings stand inside theirs. Tilted, a square is
  /// no rectangle on the screen, so scissors cannot do it. Sources tile the
  /// map apart, so the numbers are rewritten when the source changes.
  @apart
  void _mark(int source) {
    if (source == _marked) return;
    renderPass
      ..clearBindings()
      ..bindPipeline(_device.pipelines.stencil)
      ..setCullMode(gpu.CullMode.none)
      ..setDepthWriteEnable(false)
      ..setDepthCompareOperation(gpu.CompareFunction.always)
      ..setColorBlendEnable(true)
      ..setColorBlendEquation(overBlend)
      ..setStencilConfig(marks)
      ..bindUniform(
        _device.pipelines.stencilFrame,
        _device.host.emplace(
          (_device.blocks..times(_clip, 1, 1, 0, 0, 1)).frameBytes,
        ),
      );
    void square(double left, double top, double size, int reference) {
      final right = left + size, bottom = top + size;
      _square
        ..[0] = left
        ..[1] = top
        ..[2] = right
        ..[3] = top
        ..[4] = right
        ..[5] = bottom
        ..[6] = left
        ..[7] = top
        ..[8] = right
        ..[9] = bottom
        ..[10] = left
        ..[11] = bottom;
      renderPass
        ..setStencilReference(reference)
        ..bindVertexBuffer(_device.host.emplace(_squareBytes))
        ..draw(6);
    }

    void cover(int source, bool clear) {
      for (final (i, d) in _ideal[source].indexed) {
        if (_device.drawn(d) == null) continue;
        square(d.left, d.top, d.size, clear ? 0 : i + 1);
      }
      for (final (j, d) in _fallback[source].indexed) {
        final mark = _standInMark(source, j);
        if (mark == 0 || _device.drawn(d) == null) continue;
        final reference = clear ? 0 : mark;
        if (d.clips case final clips?) {
          for (final c in clips) {
            square(c.left, c.top, c.width, reference);
          }
        } else {
          square(d.left, d.top, d.size, reference);
        }
      }
    }

    if (_marked >= 0) cover(_marked, true);
    cover(source, false);
    _marked = source;
    renderPass.clearBindings();
  }

  void _stencilEquals(int reference) => renderPass
    ..setStencilReference(reference)
    ..setStencilConfig(equals);

  /// How the stencil is written and read: [marks] writes the reference,
  /// [equals] draws where it is, [once] colours a pixel once, [onceInMark]
  /// where a tile's number is too, [standsAnywhere] and [standsInMark] set
  /// [_drawnBit], and [whereStanding] draws where that is.
  static final marks = gpu.StencilConfig(
    depthStencilPassOperation: gpu.StencilOperation.setToReferenceValue,
  );
  static final equals = gpu.StencilConfig(
    compareFunction: gpu.CompareFunction.equal,
  );
  static final once = gpu.StencilConfig(
    compareFunction: gpu.CompareFunction.notEqual,
    depthStencilPassOperation: gpu.StencilOperation.setToReferenceValue,
  );
  static final onceInMark = gpu.StencilConfig(
    compareFunction: gpu.CompareFunction.equal,
    depthStencilPassOperation: gpu.StencilOperation.invert,
    writeMask: _drawnBit,
  );
  static final standsAnywhere = gpu.StencilConfig(
    depthStencilPassOperation: gpu.StencilOperation.setToReferenceValue,
    readMask: _drawnBit - 1,
    writeMask: _drawnBit,
  );
  static final standsInMark = gpu.StencilConfig(
    compareFunction: gpu.CompareFunction.equal,
    depthStencilPassOperation: gpu.StencilOperation.setToReferenceValue,
    readMask: _drawnBit - 1,
    writeMask: _drawnBit,
  );
  static final whereStanding = gpu.StencilConfig(
    compareFunction: gpu.CompareFunction.equal,
    readMask: _drawnBit,
  );

  /// Leaves [mix] of what is drawn so far and adds the rest of [before],
  /// the same picture drawn from the tiles it fades from.
  @apart
  void crossFade(gpu.Texture before, double mix) {
    _composite(before, 0, dimBlend, dim: mix);
    _composite(before, 1 - mix, addBlend);
    _marked = -1;
  }

  /// Lays [image], drawn whole, over the whole screen at [opacity].
  void composite(gpu.Texture image, double opacity) =>
      _composite(image, opacity, overBlend);

  /// Lays [image], which has [layer]'s buildings and nothing else, over what
  /// is drawn so far at [opacity], where they stand before it, and has their
  /// depth hide what is drawn later. They must not show through themselves.
  void compositeBuildings(
    gpu.Texture image,
    ExtrusionLayer layer,
    double opacity,
  ) {
    _whole = true;
    _drawBuildings(layer, _Walls.stand, 1);
    renderPass.setCullMode(gpu.CullMode.none);
    _composite(image, opacity, overBlend, standing: true);
    _clearStencil();
  }

  @apart
  void _composite(
    gpu.Texture image,
    double opacity,
    gpu.ColorBlendEquation blend, {
    double dim = 0,
    bool standing = false,
  }) {
    final p = _device.pipelines;
    _heatValues
      ..[0] = opacity
      ..[1] = dim
      ..[2] = standing ? 1 : 0;
    final nearest = gpu.SamplerOptions(
      minFilter: gpu.MinMagFilter.nearest,
      magFilter: gpu.MinMagFilter.nearest,
      widthAddressMode: gpu.SamplerAddressMode.clampToEdge,
      heightAddressMode: gpu.SamplerAddressMode.clampToEdge,
    );
    renderPass
      ..clearBindings()
      ..bindPipeline(p.composite)
      ..setCullMode(gpu.CullMode.none)
      ..setDepthWriteEnable(false)
      ..setDepthCompareOperation(gpu.CompareFunction.always)
      ..setStencilReference(standing ? _drawnBit : 0)
      ..setStencilConfig(standing ? whereStanding : gpu.StencilConfig())
      ..setColorBlendEnable(true)
      ..setColorBlendEquation(blend)
      ..bindVertexBuffer(
        gpu.BufferView(p.screen, offsetInBytes: 0, lengthInBytes: 48),
      )
      ..bindUniform(p.compositeInfo, _device.host.emplace(_heatBytes))
      ..bindTexture(p.compositeLayer, image, sampler: nearest)
      ..draw(6)
      ..clearBindings();
  }

  /// Colours a heatmap's [density] through row [row] of the ramps, as
  /// opaque as [opacity], over the whole screen.
  @apart
  void colorHeat(gpu.Texture density, double row, double opacity) {
    final ramp = _device.ramps.texture;
    if (ramp == null) return;
    _heatValues
      ..[0] = row
      ..[1] = opacity;
    final linear = gpu.SamplerOptions(
      minFilter: gpu.MinMagFilter.linear,
      magFilter: gpu.MinMagFilter.linear,
      widthAddressMode: gpu.SamplerAddressMode.clampToEdge,
      heightAddressMode: gpu.SamplerAddressMode.clampToEdge,
    );
    renderPass
      ..clearBindings()
      ..bindPipeline(_device.pipelines.heat)
      ..setCullMode(gpu.CullMode.none)
      ..setDepthWriteEnable(false)
      ..setDepthCompareOperation(gpu.CompareFunction.always)
      ..setStencilConfig(gpu.StencilConfig())
      ..setColorBlendEnable(true)
      ..setColorBlendEquation(overBlend)
      ..bindVertexBuffer(
        gpu.BufferView(
          _device.pipelines.screen,
          offsetInBytes: 0,
          lengthInBytes: 48,
        ),
      )
      ..bindUniform(
        _device.pipelines.heatInfo,
        _device.host.emplace(_heatBytes),
      )
      ..bindTexture(_device.pipelines.heatDensity, density, sampler: linear)
      ..bindTexture(_device.pipelines.heatRamp, ramp, sampler: linear)
      ..draw(6)
      ..clearBindings();
    _marked = -1;
  }

  /// Fills the screen, or the share [until] of it from its top, by [pipeline]
  /// from its one block of uniforms, [values] in [slot]. With [sky] it is laid
  /// over raised ground.
  @apart
  void fill(
    gpu.RenderPipeline pipeline,
    gpu.UniformSlot slot,
    gpu.BufferView values, {
    gpu.ColorBlendEquation? blend,
    double until = 1,
    SkyFill? sky,
  }) {
    final width = (_view.width * _frame.devicePixelRatio).round();
    final height = (_view.height * _frame.devicePixelRatio).round();
    final rows = math.min((height * until).ceil() + 1, height);
    if (rows < height) {
      renderPass.setScissor(gpu.Scissor(width: width, height: rows));
    }
    renderPass
      ..clearBindings()
      ..bindPipeline(pipeline)
      ..setCullMode(gpu.CullMode.none)
      ..setDepthWriteEnable(false)
      ..setDepthCompareOperation(
        sky == SkyFill.empty
            ? gpu.CompareFunction.lessEqual
            : gpu.CompareFunction.always,
      )
      ..setStencilConfig(gpu.StencilConfig())
      ..setColorBlendEnable(true)
      ..setColorBlendEquation(blend ?? overBlend)
      ..bindVertexBuffer(
        gpu.BufferView(
          _device.pipelines.screen,
          offsetInBytes: 0,
          lengthInBytes: 48,
        ),
      )
      ..bindUniform(slot, values);
    if (identical(pipeline, _device.pipelines.globeSky)) {
      renderPass.bindUniform(
        _device.pipelines.skyPlace,
        _device.host.emplace(
          ByteData.sublistView((sky ?? SkyFill.empty)._place),
        ),
      );
    }
    renderPass
      ..draw(6)
      ..clearBindings();
    if (rows < height) {
      renderPass.setScissor(gpu.Scissor(width: width, height: height));
    }
    _marked = -1;
  }

  /// Lays [fog] over the ground drawn so far, behind what stands in front.
  void layFog(GroundFog fog) {
    final GpuDevice(pipelines: p, :host) = _device;
    renderPass
      ..clearBindings()
      ..bindPipeline(p.fog)
      ..setCullMode(gpu.CullMode.none)
      ..setDepthWriteEnable(false)
      ..setDepthCompareOperation(
        globe == null
            ? gpu.CompareFunction.lessEqual
            : gpu.CompareFunction.always,
      )
      ..setStencilConfig(gpu.StencilConfig())
      ..setColorBlendEnable(true)
      ..setColorBlendEquation(overBlend)
      ..bindVertexBuffer(
        gpu.BufferView(p.screen, offsetInBytes: 0, lengthInBytes: 48),
      )
      ..bindUniform(p.fogPlace, host.emplace(ByteData.sublistView(fog.place)))
      ..bindUniform(p.fogInfo, host.emplace(ByteData.sublistView(fog.info)))
      ..draw(6)
      ..clearBindings();
    _marked = -1;
  }

  /// Whether a tile in view has anything of [run]'s layers to draw.
  bool holds(StyleRun run) {
    final source = run.source;
    if (source < 0 || source >= _ideal.length) return false;
    return _anyHas(_ideal[source], run) || _anyHas(_fallback[source], run);
  }

  @apart
  bool _anyHas(List<TileDraw> tiles, StyleRun run) {
    for (final d in tiles) {
      final stream = _device.drawn(d)?.stream;
      if (stream != null &&
          stream.layerFirst[run.first] != stream.layerFirst[run.end]) {
        return true;
      }
    }
    return false;
  }

  /// Draws the paint layers of [runs] into this pass.
  @apart
  void drawRuns(Iterable<StyleRun> runs) {
    _writeUniforms(runs);
    var bound = false;
    for (final run in runs) {
      if (!holds(run)) continue;
      final source = run.source;
      final clipped = _clips(source);
      if (clipped && _marked != source) {
        _mark(source);
        bound = false;
      }
      if (!bound) {
        renderPass
          ..clearBindings()
          ..bindPipeline(_device.pipelines.flat)
          ..setDepthWriteEnable(false)
          ..setDepthCompareOperation(
            raise && !adding
                ? gpu.CompareFunction.lessEqual
                : gpu.CompareFunction.always,
          )
          ..setCullMode(gpu.CullMode.none)
          ..setColorBlendEnable(true)
          ..setColorBlendEquation(adding ? addBlend : overBlend);
        _bindShared();
        _wide = _plain = false;
        _area = GpuStream.whole;
        bound = true;
      }
      // As MapLibre, a circle is kept by the one tile its centre is in and
      // drawn whole, past that tile's square.
      bool drawnWhole(PaintLayer layer) =>
          layer is CircleLayer || layer is HeatmapLayer;
      final want = standing;
      // Unclipped, as on the globe, stand-ins are drawn whole under the
      // tiles that are ready, which draw over them, and the coarsest first,
      // so a coarse one's water does not cover a finer one's land. Heat adds
      // up instead, so a ready tile a stand-in already covers is left out.
      final fallback = clipped ? _fallback[source] : _coarseFirst[source];
      bool underStandIn(TileDraw d) => fallback.any(
        (f) =>
            f.left <= d.left + 0.5 &&
            f.top <= d.top + 0.5 &&
            f.left + f.size >= d.left + d.size - 0.5 &&
            f.top + f.size >= d.top + d.size - 0.5,
      );
      if (want == null) {
        for (final (j, d) in fallback.indexed) {
          if (clipped) _stencilEquals(_standInMark(source, j));
          _drawFlat(d, run);
        }
      } else {
        for (var at = run.first; at < run.end; at++) {
          if (drawnWhole(_sheet.layers[at]) != want) continue;
          for (final (j, d) in fallback.indexed) {
            if (clipped) _stencilEquals(_standInMark(source, j));
            _drawFlat(d, StyleRun.vector(source, at, at + 1));
          }
        }
      }
      var at = run.first;
      while (at < run.end) {
        final whole = drawnWhole(_sheet.layers[at]);
        final skip =
            (!adding && _sheet.layers[at] is HeatmapLayer) ||
            (want != null && whole != want);
        var end = at + 1;
        while (end < run.end && drawnWhole(_sheet.layers[end]) == whole) {
          end++;
        }
        final part = StyleRun.vector(source, at, end);
        if (whole) renderPass.setStencilConfig(gpu.StencilConfig());
        for (final (i, d) in _ideal[source].indexed) {
          if (skip) break;
          if (adding && fallback.isNotEmpty && underStandIn(d)) continue;
          if (clipped && !whole) _stencilEquals(i + 1);
          _drawFlat(d, part);
        }
        at = end;
      }
      renderPass.setStencilConfig(gpu.StencilConfig());
    }
  }

  /// Binds what every tile's flat layers read: the sprite sheet, the line
  /// ramps, and flat ground unless they are raised.
  @apart
  void _bindShared() {
    final GpuDevice(:pipelines, :host) = _device;
    _device.sprites.bind(renderPass, pipelines, host);
    if (!raise) {
      _device.heights.bind(renderPass, pipelines, host, null, null, flat: true);
    }
  }

  /// Each tile's frame block as written in this pass, the same for every
  /// run of its layers, and the one its fills' outlines are drawn with.
  /// [raise] and [globe] are set before the pass's first draw.
  final Map<TileDraw, gpu.BufferView> _tileFrames = Map.identity();
  final Map<TileDraw, gpu.BufferView> _outlineFrames = Map.identity();

  @apart
  gpu.BufferView _tileFrame(TileDraw d, {bool outline = false}) {
    final kept = outline ? _outlineFrames : _tileFrames;
    if (kept[d] case final view?) return view;
    final blocks = _device.blocks;
    blocks.times(
      _clip,
      d.size / tileExtent,
      raise ? _perMetre : 1,
      d.left,
      d.top,
      1,
    );
    return kept[d] = _device.host.emplace(
      blocks.mapFor(
        globe,
        d.tile.id,
        _styleZoom.floor(),
        dashMix: _frame.dashFade.mix,
        rampRows: _device.ramps.rowCount,
        edges: outline
            ? FillEdges.lines
            : _outlines == 0
            ? FillEdges.none
            : standing == false
            ? FillEdges.quadsInPart
            : FillEdges.quads,
        deep: raise && !adding,
        outlines: _outlines,
      ),
    );
  }

  /// The slots of [data]'s segment [s], drawn [scale] pixels a tile unit.
  @apart
  gpu.BufferView _slotsOf(TileDraw d, TileGpu data, int s, double scale) {
    final paints = _device.paints;
    final slots = paints.slotsOf(data, scale, d.gate(_styleZoom));
    if (slots.views[s] case final view?) return view;
    final stream = data.stream!;
    final segments = stream.segments;
    final next = s + GpuStream.segmentLength + 2;
    return slots.views[s] = paints.write(
      paints.fill(
        _sheet,
        d,
        data,
        segments[s + 2],
        next < segments.length ? segments[next] : stream.slots.length,
        scale,
        _context,
        _styleZoom,
        _view.bearing,
      ),
    );
  }

  /// Writes the frame block and the slots [runs] draw each tile with,
  /// before the first of them is drawn. On the web a uniform write reaches
  /// the GPU at the next draw, so written as they are drawn each draw
  /// sends its own; written first, they go together.
  @apart
  void _writeUniforms(Iterable<StyleRun> runs) {
    for (final run in runs) {
      final source = run.source;
      if (source < 0 || source >= _ideal.length) continue;
      for (final d in _ideal[source]) {
        _writeTile(d, run);
      }
      for (final d in _fallback[source]) {
        _writeTile(d, run);
      }
    }
  }

  @apart
  void _writeTile(TileDraw d, StyleRun run) {
    final data = _device.drawn(d);
    final stream = data?.stream;
    if (data == null || stream == null) return;
    final from = stream.layerFirst[run.first];
    final to = stream.layerFirst[run.end];
    if (from == to) return;
    _tileFrame(d);
    final scale = d.size / tileExtent;
    final segments = stream.segments;
    for (var s = 0; s < segments.length; s += GpuStream.segmentLength) {
      if (segments[s] < to && segments[s] + segments[s + 1] > from) {
        _slotsOf(d, data, s, scale);
      }
    }
    if (!_outlinesAsLines) return;
    final outlines = stream.outlines;
    for (var o = 0; o < outlines.length; o += 4) {
      final layer = outlines[o];
      if (layer < run.first || layer >= run.end || !_shows(d, layer)) continue;
      _tileFrame(d, outline: true);
      _slotsOf(d, data, outlines[o + 1] * GpuStream.segmentLength, scale);
    }
  }

  /// Whether the flat pipeline bound is the one for wide streams.
  bool _wide = false;

  /// Whether the flat pipeline bound is the one for plain fills and lines.
  bool _plain = false;

  /// Whether plain fills and lines are drawn with a pipeline of their own:
  /// on the flat map, and not in browsers, which would wait for its shaders.
  bool get _apartPlain =>
      !kIsWeb && !raise && !adding && globe == null && _view.globe == null;

  /// The size of vertices the flat pipeline bound draws.
  int _area = GpuStream.whole;

  /// Binds what draws tile [d]'s vertices of size [area], when it is not bound
  /// already.
  void _useArea(TileDraw d, GpuStream stream, int area) {
    final plain = _apartPlain && area != GpuStream.whole;
    final wide = area == GpuStream.whole && stream.wide;
    final same = plain == _plain && wide == _wide;
    if (same && area == _area) {
      if (!_tileBound) _bindTile(d);
      return;
    }
    _area = area;
    _firstVertex = -1;
    final pipelines = _device.pipelines;
    final pipeline = switch (area) {
      GpuStream.places => plain ? pipelines.plainPlaces : pipelines.flatPlaces,
      GpuStream.strokes =>
        plain ? pipelines.plainStrokes : pipelines.flatStrokes,
      _ => wide ? pipelines.flatWide : pipelines.flat,
    };
    if (same) {
      renderPass.bindPipeline(pipeline);
      if (!_tileBound) _bindTile(d);
      return;
    }
    _plain = plain;
    _wide = wide;
    if (wide) _device.drawsWide = true;
    // On the web a program starts with none of the last one's uniforms.
    renderPass
      ..clearBindings()
      ..bindPipeline(pipeline);
    if (!plain) _bindShared();
    _bindTile(d);
  }

  /// Whether what every draw of the tile being drawn shares is bound.
  bool _tileBound = false;

  void _bindTile(TileDraw d) {
    _tileBound = true;
    if (raise) {
      _device.heights.bind(
        renderPass,
        _device.pipelines,
        _device.host,
        _frame.terrain,
        d.tile.id,
        flat: true,
      );
    }
    _bindFrame(d, outline: _outlining);
    _firstVertex = -1;
    _boundSegment = -1;
  }

  void _bindFrame(TileDraw d, {bool outline = false}) {
    final pipelines = _device.pipelines;
    renderPass.bindUniform(
      _plain ? pipelines.plainFrame : pipelines.flatFrame,
      _tileFrame(d, outline: outline),
    );
  }

  /// Draws [run]'s layers of tile [d].
  @apart
  void _drawFlat(TileDraw d, StyleRun run) {
    final data = _device.drawn(d);
    final stream = data?.stream;
    if (data == null || stream == null) return;
    final from = stream.layerFirst[run.first];
    final to = stream.layerFirst[run.end];
    if (from == to) return;
    final scale = d.size / tileExtent;
    _outlining = _tileBound = false;
    // As MapLibre, a fill's outline is drawn after the fill and before the
    // next layer: lines through the fill's own vertices.
    final outlines = stream.outlines;
    var done = from;
    for (var o = 0; o < outlines.length; o += 4) {
      final layer = outlines[o];
      if (layer < run.first || layer >= run.end) continue;
      final end = stream.layerFirst[layer + 1];
      if (!_shows(d, layer)) {
        // A layer with so many edges costs more than the draw it splits.
        _drawShown(d, data, stream, scale, done, stream.layerFirst[layer]);
        done = math.max(done, end);
        continue;
      }
      if (!_outlinesAsLines) continue;
      _drawShown(d, data, stream, scale, done, end);
      done = math.max(done, end);
      if (!_outlining) {
        _outlining = true;
        if (_tileBound) _bindFrame(d, outline: true);
        renderPass.setPrimitiveType(gpu.PrimitiveType.line);
      }
      final s = outlines[o + 1] * GpuStream.segmentLength;
      _useArea(d, stream, stream.segments[s + 4]);
      _bindSegment(d, data, s, scale);
      _drawIndices(stream, data, outlines[o + 2], outlines[o + 3]);
    }
    _drawShown(d, data, stream, scale, done, to);
    if (_outlining) renderPass.setPrimitiveType(gpu.PrimitiveType.triangle);
  }

  /// Whether fills of many edges have their outlines drawn as lines. Those are
  /// faded by where they land on the screen, which a tile of raised ground's
  /// texture is not.
  bool get _outlinesAsLines => _outlines > 0 && standing != false;

  /// How much fills' outlines show.
  late final double _outlines = sampled ? _frame.outlines : 1;

  /// Whether the pass is set to draw the tile's outlines.
  bool _outlining = false;

  /// Whether tile [d] shows the style's layer [layer] at the frame's zoom.
  bool _shows(TileDraw d, int layer) =>
      _sheet.layers[layer].showsAt(d.gate(_styleZoom));

  /// The segment of the tile being drawn whose slots are bound, or -1.
  int _boundSegment = -1;

  @apart
  void _bindSegment(TileDraw d, TileGpu data, int s, double scale) {
    if (s == _boundSegment) return;
    _boundSegment = s;
    renderPass.bindUniform(
      _plain ? _device.pipelines.plainSlots : _device.pipelines.flatSlots,
      _slotsOf(d, data, s, scale),
    );
  }

  /// Draws the indices [from] to [to] of [stream] but for those of large
  /// layers that do not show at the frame's zoom.
  void _drawShown(
    TileDraw d,
    TileGpu data,
    GpuStream stream,
    double scale,
    int from,
    int to,
  ) {
    var at = from;
    for (final layer in stream.heavyLayers) {
      final first = stream.layerFirst[layer],
          end = stream.layerFirst[layer + 1];
      if (first >= to) break;
      if (end <= at || _shows(d, layer)) continue;
      _drawSegments(d, data, stream, scale, at, math.min(first, to));
      at = end;
    }
    _drawSegments(d, data, stream, scale, at, to);
  }

  /// Draws the indices [from] to [to] of [stream], each segment's with its
  /// own slots.
  @apart
  void _drawSegments(
    TileDraw d,
    TileGpu data,
    GpuStream stream,
    double scale,
    int from,
    int to,
  ) {
    if (from >= to) return;
    if (_outlining) {
      _outlining = false;
      renderPass.setPrimitiveType(gpu.PrimitiveType.triangle);
      _bindFrame(d);
    }
    final segments = stream.segments;
    for (var s = 0; s < segments.length; s += GpuStream.segmentLength) {
      final first = math.max(segments[s], from);
      final count = math.min(segments[s] + segments[s + 1], to) - first;
      if (count <= 0) continue;
      _useArea(d, stream, segments[s + 4]);
      _bindSegment(d, data, s, scale);
      final index = segments[s + 3] + first - segments[s];
      _drawIndices(stream, data, index, count);
      bytes +=
          count *
          stream.verticesPerIndex *
          (_plain ? GpuDevice.plainVertexBytes : GpuDevice.flatVertexBytes);
    }
  }

  /// Draws [count] of [stream]'s indices from [first], each page's with its
  /// own vertices.
  @apart
  void _drawIndices(GpuStream stream, TileGpu data, int first, int count) {
    final pages = stream.pages, last = first + count;
    var from = first;
    for (var p = 0; p < pages.length && from < last; p += 2) {
      final end = p + 2 < pages.length ? pages[p + 2] : stream.indexCount;
      if (end <= from) continue;
      _bindVertices(stream, data, pages[p + 1]);
      final to = math.min(end, last);
      _drawBound(stream, data, from, to - from);
      from = to;
    }
    if (from >= last) return;
    if (pages.isEmpty) _bindVertices(stream, data, 0);
    _drawBound(stream, data, from, last - from);
  }

  void _drawBound(GpuStream stream, TileGpu data, int first, int count) {
    final size = stream.indexSize;
    renderPass
      ..bindIndexBuffer(
        gpu.BufferView(
          data.indexBuffer!,
          offsetInBytes: data.indexOffset + first * size,
          lengthInBytes: count * size,
        ),
        size == 2 ? gpu.IndexType.int16 : gpu.IndexType.int32,
      )
      ..drawIndexed(count);
  }

  /// The vertex of the tile being drawn, of those of its size, that indices
  /// count from.
  int _firstVertex = 0;

  void _bindVertices(GpuStream stream, TileGpu data, int first) {
    if (first == _firstVertex) return;
    _firstVertex = first;
    final skipped = stream.starts[_area] + first * stream.strideOf(_area);
    renderPass.bindVertexBuffer(
      gpu.BufferView(
        data.buffer!,
        offsetInBytes: data.vertexOffset + skipped,
        lengthInBytes: stream.vertexBytes - skipped,
      ),
    );
  }

  /// Lays the buildings' light and shade on the ground.
  @apart
  void layLight() {
    city?.layGround(_device, renderPass);
    _marked = -1;
  }

  /// Draws the app's [layer] as part of [frame], and puts the pass back as
  /// the map's own layers expect it.
  void drawCustom(VmapCustomLayer layer, VmapCustomFrame frame) {
    renderPass
      ..clearBindings()
      ..setCullMode(gpu.CullMode.none)
      ..setWindingOrder(gpu.WindingOrder.clockwise)
      ..setDepthWriteEnable(true)
      ..setDepthCompareOperation(gpu.CompareFunction.lessEqual)
      ..setStencilConfig(gpu.StencilConfig())
      ..setColorBlendEnable(true)
      ..setColorBlendEquation(overBlend);
    try {
      layer.draw(frame, renderPass);
    } finally {
      final width = (_view.width * _frame.devicePixelRatio).round();
      final height = (_view.height * _frame.devicePixelRatio).round();
      renderPass
        ..clearBindings()
        ..setPrimitiveType(gpu.PrimitiveType.triangle)
        ..setStencilConfig(gpu.StencilConfig())
        ..setCullMode(gpu.CullMode.none)
        ..setViewport(gpu.Viewport(width: width, height: height))
        ..setScissor(gpu.Scissor(width: width, height: height));
    }
  }

  /// Draws [layer]'s buildings at [opacity], standing and depth tested,
  /// after the flat layers. Below 1 they are drawn as
  /// MapLibre draws them, in this pass: their depth alone first, then their
  /// colour where it is the nearest, each pixel once, so the walls behind
  /// do not show through those in front. So are those that come in, after the
  /// others, which are drawn once and show through them. With [whole] none of
  /// them shows only in part, so that they are drawn once.
  void drawBuildings(
    ExtrusionLayer layer, {
    double opacity = 1,
    bool whole = false,
  }) {
    if (opacity <= 0) return;
    _whole = whole;
    if (!drawsTwice(layer, opacity, whole: whole)) {
      _drawBuildings(layer, _Walls.whole, 1);
    } else {
      final all = _allTwice(layer, opacity);
      if (!all) _drawBuildings(layer, _Walls.whole, 1, coming: false);
      final coming = all ? null : true;
      _drawBuildings(layer, _Walls.depth, 1, coming: coming);
      _drawBuildings(layer, _Walls.colour, opacity, coming: coming);
      _clearStencil();
    }
    renderPass.setCullMode(gpu.CullMode.none);
  }

  /// Whether the frame's spotlight lights the ground. Raised ground and the
  /// globe have none.
  bool get beams =>
      (_frame.spotlight?.ground?.a ?? 0) > 0 &&
      _view.globe == null &&
      _frame.terrain == null;

  /// Lays the spotlight's light on the ground, once the buildings that stand in
  /// front of it are drawn: their depth hides it.
  void layBeam() {
    if (!beams) return;
    final spot = _frame.spotlight!, color = spot.ground!;
    renderPass
      ..clearBindings()
      ..bindPipeline(_device.pipelines.beam)
      ..setDepthWriteEnable(false)
      ..setDepthCompareOperation(gpu.CompareFunction.lessEqual)
      ..setStencilConfig(gpu.StencilConfig())
      ..setColorBlendEnable(true)
      ..setColorBlendEquation(overBlend)
      ..bindVertexBuffer(
        gpu.BufferView(
          _device.pipelines.fan,
          offsetInBytes: 0,
          lengthInBytes: GpuPipelines.fanCorners * 8,
        ),
      )
      ..bindUniform(
        _device.pipelines.beamInfo,
        _device.host.emplace(
          _device.blocks.beam(_clip, spot, color, _view, _frame.origin),
        ),
      )
      ..draw(GpuPipelines.fanCorners)
      ..clearBindings();
    // The next layer marks its tiles again.
    _marked = -1;
  }

  bool _whole = false;

  /// Whether [drawBuildings] draws all of [layer]'s twice if it does any.
  bool _allTwice(ExtrusionLayer layer, double opacity) =>
      opacity < 1 || (layer.nearestOnly && _cityOf(layer) == null);

  /// Whether [drawBuildings] draws some of [layer]'s twice.
  bool drawsTwice(
    ExtrusionLayer layer,
    double opacity, {
    required bool whole,
  }) =>
      opacity < 1 ||
      (!whole && _comesIn(layer)) ||
      (layer.nearestOnly && _cityOf(layer) == null);

  /// How much of themselves the buildings of [layer] in [d] show.
  double _seen(ExtrusionLayer layer, TileDraw d) =>
      _whole ? 1 : _come(layer, d);

  double _come(ExtrusionLayer layer, TileDraw d) => _frame.looksAfter(layer)
      ? MapLook.seen(1 - d.sunk) * _frame.shown * (_new?[d] ?? 1)
      : 1;

  /// How much the distant tiles show that come in where no buildings stood.
  /// Others rise from the ground.
  Map<TileDraw, double>? _new;

  /// Has the buildings come in by themselves that a fade of the ground alone
  /// leaves out.
  void bringIn() {
    final before = _frame.before, far = _far;
    if (before == null || far == null) return;
    final coming = Map<TileDraw, double>.identity();
    for (final d in before.coming(far)) {
      coming[d] = before.mix;
    }
    if (coming.isNotEmpty) _new = coming;
  }

  /// Whether some of [layer]'s buildings show only in part.
  bool _comesIn(ExtrusionLayer layer) {
    if (!_frame.looksAfter(layer)) return false;
    if (_frame.shown < 1) return true;
    bool part(List<TileDraw> tiles) =>
        tiles.any((d) => _stands(layer, d) && _come(layer, d) < 1);
    return _ideal.any(part) ||
        _fallback.any(part) ||
        (_far?.any(part) ?? false);
  }

  /// Whether a tile in view shows [layer]'s buildings.
  @apart
  bool showsBuildings(ExtrusionLayer layer) {
    final far = _far;
    for (var source = 0; source < _ideal.length; source++) {
      if (_anyStands(layer, _ideal[source]) ||
          _anyStands(layer, _fallback[source]) ||
          (far != null && _anyStands(layer, far[source]))) {
        return true;
      }
    }
    return false;
  }

  bool _anyStands(ExtrusionLayer layer, List<TileDraw> tiles) {
    for (final d in tiles) {
      if (_stands(layer, d)) return true;
    }
    return false;
  }

  /// Whether [d] has buildings of [layer] to stand, at the zoom its layers
  /// are shown by.
  bool _stands(ExtrusionLayer layer, TileDraw d) =>
      (only?.contains(d) ?? true) &&
      (_frame.shown > 0 || !_frame.looksAfter(layer)) &&
      d.tile.extrusions.isNotEmpty &&
      layer.showsAt(d.gate(_styleZoom));

  /// The style's own light for [layer], where the style lights it.
  CityLight? _cityOf(ExtrusionLayer layer) =>
      _frame.looksAfter(layer) ? city : null;

  /// Draws those of [layer]'s buildings that show only in part if [coming],
  /// those that show whole if not, and all when that is null.
  @apart
  void _drawBuildings(
    ExtrusionLayer layer,
    _Walls walls,
    double opacity, {
    bool? coming,
  }) {
    bool stands(TileDraw d) =>
        _stands(layer, d) && (coming == null || coming == _seen(layer, d) < 1);
    final city = _cityOf(layer);
    final stand = walls == _Walls.stand;
    List<TileDraw> standing(List<TileDraw> tiles) => [
      for (final d in tiles)
        if (stands(d)) d,
    ];
    final own = _frame.sheet.buckets[layer.bucket].source;
    for (var source = 0; source < _ideal.length; source++) {
      if (source != own) continue;
      final all = _ideal[source], fallback = _fallback[source];
      // A stand-in no other tile overlaps, as the four under a missing
      // tile, has no building another tile draws too, so its buildings are
      // drawn whole: cut to its square they would lose what stands over
      // the tiles beside it.
      final alone = <TileDraw>[], shared = <TileDraw>[];
      final sharedMarks = <int>[];
      for (final (j, f) in fallback.indexed) {
        if (!stands(f)) continue;
        final overlaps =
            all.any(f.overlaps) ||
            fallback.any((o) => !identical(o, f) && o.overlaps(f));
        if (overlaps) {
          shared.add(f);
          sharedMarks.add(_standInMark(source, j));
        } else {
          alone.add(f);
        }
      }
      final ideal = standing(all);
      final far = standing(_far?[source] ?? const []);
      final standIn = shared.isNotEmpty && _clips(source);
      if (ideal.isEmpty && alone.isEmpty && !standIn && far.isEmpty) {
        continue;
      }
      if (standIn) _mark(source);
      renderPass
        ..clearBindings()
        ..bindPipeline(
          stand
              ? _device.pipelines.stand
              : city == null
              ? _device.pipelines.buildings
              : _device.pipelines.city,
        )
        // As MapLibre, walls facing away are not drawn, so they do not show
        // through a pattern's clear parts.
        ..setCullMode(gpu.CullMode.backFace)
        ..setWindingOrder(gpu.WindingOrder.clockwise)
        ..setColorBlendEnable(true)
        ..setDepthWriteEnable(walls != _Walls.colour)
        ..setDepthCompareOperation(gpu.CompareFunction.lessEqual);
      switch (walls) {
        case _Walls.whole:
          renderPass
            ..setColorBlendEquation(overBlend)
            ..setStencilConfig(gpu.StencilConfig());
        case _Walls.depth:
          renderPass
            ..setColorBlendEquation(keepColour)
            ..setStencilConfig(gpu.StencilConfig());
        case _Walls.stand:
          renderPass.setColorBlendEquation(keepColour);
          _markStanding();
        case _Walls.colour:
          renderPass
            ..setColorBlendEquation(overBlend)
            ..setStencilReference(_drawn)
            ..setStencilConfig(once);
      }
      if (city != null && !stand) {
        city.bindBuildings(_device, renderPass);
      } else if (!stand) {
        _device.sprites.bindBuildings(
          renderPass,
          _device.pipelines,
          _device.host,
          wallShade: _wallShade(layer),
        );
      }
      _drawBuildingsOf(layer, ideal, opacity, stand: stand);
      _drawBuildingsOf(layer, alone, opacity, stand: stand);
      _drawBuildingsOf(layer, far, opacity, stand: stand);
      if (standIn) {
        for (final (k, f) in shared.indexed) {
          final mark = sharedMarks[k];
          if (walls == _Walls.colour) {
            // Only over the squares it stands in for, where nothing is
            // coloured yet; coloured, its number gains [_drawnBit].
            renderPass
              ..setStencilReference(mark)
              ..setStencilConfig(onceInMark);
          } else if (stand) {
            _markStanding(mark);
          } else {
            _stencilEquals(mark);
          }
          _drawBuildingsOf(layer, [f], opacity, stand: stand);
        }
      }
    }
  }

  /// Has what is drawn set [_drawnBit] where nothing hides it, over the
  /// squares of tile [mark] alone if it is given.
  void _markStanding([int? mark]) => renderPass
    ..setStencilReference(_drawnBit | (mark ?? 0))
    ..setStencilConfig(mark == null ? standsAnywhere : standsInMark);

  /// The stencil value of a pixel translucent buildings have coloured.
  static const _drawn = 0xFF;

  /// The bit a stand-in's translucent buildings set where they coloured,
  /// above every tile's number.
  static const _drawnBit = 0x80;

  /// Zeroes the stencil over the whole screen, so tiles mark it again.
  void _clearStencil() {
    renderPass
      ..clearBindings()
      ..bindPipeline(_device.pipelines.stencil)
      ..setCullMode(gpu.CullMode.none)
      ..setDepthWriteEnable(false)
      ..setDepthCompareOperation(gpu.CompareFunction.always)
      ..setColorBlendEnable(true)
      ..setColorBlendEquation(keepColour)
      ..setStencilReference(0)
      ..setStencilConfig(marks)
      ..bindVertexBuffer(
        gpu.BufferView(
          _device.pipelines.quad,
          offsetInBytes: 0,
          lengthInBytes: 48,
        ),
      )
      ..bindUniform(
        _device.pipelines.stencilFrame,
        _device.host.emplace(FrameBlocks.wholeScreen),
      )
      ..draw(6)
      ..clearBindings();
    _marked = -1;
  }

  double _wallShade(ExtrusionLayer layer) =>
      finiteOr(layer.wallShade?.call(_context), 0).clamp(0, 1).toDouble();

  @apart
  void _drawBuildingsOf(
    ExtrusionLayer layer,
    List<TileDraw> tiles,
    double opacity, {
    bool stand = false,
  }) {
    final view = _view;
    final city = _cityOf(layer);
    final perMetre = perMetreAt(view);
    final host = _device.host;
    final standing = _frame.looksAfter(layer) ? _frame.standing : 1.0;
    final (mx, my) = _moved(layer);
    final eye = view.eye, origin = _frame.origin;
    final reach = _frame.farBuildings?.reach;
    final terrain = _frame.terrain;
    final shaded = _wallShade(layer) > 0
        ? finiteOr(layer.wallShadeReach?.call(_context), 3)
        : 0.0;
    var grounded = false, unpatterned = false;
    for (final d in tiles) {
      final data = _device.drawn(d);
      if (data == null) continue;
      if (data.buildings.every(
        (b) =>
            b.extrusion.bucket != layer.bucket ||
            _seenOf(layer, d, b).runs.isEmpty,
      )) {
        continue;
      }
      if (terrain != null || !grounded) {
        grounded = true;
        _device.heights.bind(
          renderPass,
          _device.pipelines,
          _device.host,
          terrain,
          d.tile.id,
          city: city != null,
          stand: stand,
        );
      }
      final unit = d.size / tileExtent;
      final blocks = _device.blocks
        ..times(
          _clip,
          unit,
          perMetre,
          d.left + mx,
          d.top + my,
          opacity * _seen(layer, d),
        )
        ..buildingTile(
          view.globe,
          d.tile.id,
          shiftX: mx / unit,
          shiftY: my / unit,
          eyeX: (eye.x - origin.dx - d.left - mx) / unit,
          eyeY: (eye.y - origin.dy - d.top - my) / unit,
          eyeHeight: eye.height / unit,
          reach: reach == null ? 0 : reach.distance / unit,
          deep: terrain != null,
          sunk: 1 - (1 - d.sunk) * standing,
          wallShadeReach: shaded,
        );
      city?.place(d, blocks.building, FrameBlocks.place);
      renderPass.bindUniform(
        stand
            ? _device.pipelines.standFrame
            : city == null
            ? _device.pipelines.buildingFrame
            : _device.pipelines.cityFrame,
        host.emplace(blocks.buildingBytes),
      );
      blocks.spotOn(
        origin.dx + d.left + mx,
        origin.dy + d.top + my,
        unit,
        perMetre,
      );
      renderPass.bindUniform(
        stand
            ? _device.pipelines.standSpot
            : city == null
            ? _device.pipelines.buildingSpot
            : _device.pipelines.citySpot,
        host.emplace(blocks.spotBytes),
      );
      for (final b in data.buildings) {
        if (b.extrusion.bucket != layer.bucket) continue;
        final plain = b.extrusion.patterns.isEmpty;
        if (!stand && city == null && !(plain && unpatterned)) {
          unpatterned = plain;
          renderPass.bindUniform(
            _device.pipelines.buildingPatterns,
            host.emplace(
              _device.sprites.patternsOf(
                b.extrusion,
                d.size / tileExtent,
                patternGrowth(_styleZoom),
                d.tile.id,
                _styleZoom.floor(),
              ),
            ),
          );
        }
        final seen = _seenOf(layer, d, b);
        b.draw(renderPass, data, seen);
        bytes +=
            seen.vertices *
            (stand ? GpuDevice.standVertexBytes : _wallBytes(layer));
      }
    }
  }
}

/// What a building draw writes: everything, depth alone, colour alone where
/// the depth already drawn is its own, or depth and a mark where it stands
/// before all else.
enum _Walls { whole, depth, colour, stand }
