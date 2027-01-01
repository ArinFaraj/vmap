import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Offset, Rect;

import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;

import '../apart.dart';
import '../camera/view.dart';
import '../render/map_renderer.dart';
import '../style/expr.dart';
import '../style/look.dart';
import '../style/style_model.dart';
import '../terrain/terrain.dart' show perMetreAt;
import '../tiles/built_tile.dart' show tileExtent;
import '../tiles/extrusion.dart' show BuiltExtrusion;
import '../tiles/tile_id.dart';
import '../tiles/tiles.dart';
import 'gpu_device.dart';
import 'gpu_pipelines.dart';
import 'gpu_shim/gpu.dart' as gpu;
import 'gpu_uniforms.dart' show FrameBlocks;
import 'make_texture.dart';
import 'parts_in_view.dart';
import 'pass_target.dart';

/// Where a tile of the light map lies in the world, which no camera moves, the
/// style's source it is of, and whether deeper tiles have the same buildings.
typedef _Held = ({double left, double top, double size, int source, bool deep});

/// The middle of a square of the light map in the world, and half its width.
typedef _Place = ({double x, double y, double span});

/// One of the light map's two squares: where it is and what it holds.
class _Square {
  _Square({required this.far});

  final bool far;

  /// Where the view would have it, and where it was made.
  _Place wanted = _nowhere, made = _nowhere;
  static const _Place _nowhere = (x: 0, y: 0, span: 1);

  static const whole = Rect.fromLTRB(-1, -1, 1, 1);

  /// Has it go to [x], [y] in steps of [step], unless it is within [off] of
  /// there.
  void want(
    double x,
    double y,
    double span, {
    required double step,
    required double off,
  }) {
    if (made.span == span &&
        (made.x - x).abs() <= off &&
        (made.y - y).abs() <= off) {
      wanted = made;
      return;
    }
    double snap(double v) => (v / step).roundToDouble() * step;
    wanted = (x: snap(x), y: snap(y), span: span);
  }

  Map<LoadedTile, _Held> held = const {};

  /// The tiles of [held] whose buildings were still rising as it was made.
  Set<LoadedTile> rising = const {};

  /// Whether what stands in a tile is in it, as far as it was asked.
  Expando<bool> reached = Expando();

  /// Since it was made.
  final Stopwatch clock = Stopwatch();

  /// Whether there is anything of it to read.
  bool get there => made != _nowhere;

  /// Becomes [next], which was made in its place.
  void take(_Square next) {
    made = next.made;
    held = next.held;
    rising = next.rising;
    reached = next.reached;
    clock
      ..reset()
      ..start();
  }

  void letGo() {
    made = _nowhere;
    held = const {};
    rising = const {};
  }
}

/// The light of a style with a [MapLook] on its buildings and flat ground.
///
/// The buildings around the view are drawn into two maps of two squares, near
/// and far: how high they stand as the sun sees them, and as seen from
/// straight above. A soft map is made from both: how open the sky is, and the
/// ground's soft shadows. They are held to the ground and made again only when
/// the view leaves them or a tile comes or goes, so a moving frame just reads
/// the first and the soft one. The other is let go once none was made, and the
/// map has not moved, for [_lingers].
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
  final Stopwatch _moved = Stopwatch();
  MapView? _seen;
  final _Square _near = _Square(far: false), _far = _Square(far: true);
  late final List<_Square> _squares = [_near, _far];
  (double, double, double)? _sun;

  /// What is being made: a square as it will be, seen from above by now, the
  /// part of it that is new, and the square whose place it takes.
  ({_Square next, _Square of, Rect part, StyleSheet sheet})? _making;

  /// Whether what was being made was let go before the next frame came: where
  /// frames take that long it is made in one, or it would never be done.
  bool _cutShort = false;

  /// Since the last frame, and whether that was so long ago that shade left
  /// for one more is seen.
  final Stopwatch _sinceLast = Stopwatch();
  bool _slow = false;
  static const _slowMs = 100;

  /// Since the light map began to wait for frames with less to draw.
  final Stopwatch _putOff = Stopwatch();

  /// How much of the shade of buildings that rose as the light map was made
  /// waits for them.
  double _waits = 0;
  bool _mapped = false;

  /// Frames since the light map was last read.
  int _idle = 0;

  /// Whether the last frame read the light map.
  bool get mapped => _mapped;

  /// Whether buildings cast shadows; without, those there are fade out and the
  /// light map is let go.
  bool casts = true;

  /// Since the shadows began to leave.
  final Stopwatch _leaving = Stopwatch();
  static const _leavesMs = 400;

  /// How much of the shadows is left, from 1 to 0.
  double _left = 1;

  double _leave() {
    if (casts) {
      _leaving
        ..stop()
        ..reset();
      return 1;
    }
    if (!_mapped) return 0;
    _leaving.start();
    return math.max(0, 1 - _leaving.elapsedMilliseconds / _leavesMs);
  }

  /// Whether the last frame has shadows or haze for the ground.
  bool get lays => _mapped || _hazy > 0;
  double _hazy = 0;

  /// How long the light map waits to be made again for tiles that came.
  @visibleForTesting
  static int remakesMs = 250;

  /// About what the vertices of the light map drawn for the last frame handed
  /// on, in bytes.
  double bytes = 0;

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

  /// Draws nothing with one of the pipelines that make the light map, [step]
  /// below [steps].
  @apart
  void drawNothing(
    GpuDevice device,
    List<gpu.CommandBuffer> buffers,
    int step,
  ) {
    final GpuDevice(pipelines: p, :host) = device;
    const size = 4;
    PassTarget target(gpu.PixelFormat format, {bool depth = true}) =>
        PassTarget(
          makeTexture(
            gpu.StorageMode.devicePrivate,
            size,
            size,
            format: format,
          ),
          depth: !depth
              ? null
              : device.scratch(
                  size,
                  size,
                  gpu.gpuContext.defaultDepthStencilFormat,
                  1,
                ),
        );
    final commands = gpu.gpuContext.createCommandBuffer();
    buffers.add(commands);
    switch (step) {
      case 0:
        _castPass(p, target(_heights).begin(commands))
          ..bindVertexBuffer(p.nothing)
          ..bindUniform(p.castInfo, host.emplace(_infoBytes))
          ..draw(3);
      case 1:
        _clear(device, target(_heights).begin(commands));
      case 2:
        _softPass(
            p,
            target(
              gpu.PixelFormat.r8g8b8a8UNormInt,
              depth: false,
            ).begin(commands),
            device.sprites.blank,
            device.sprites.blank,
          )
          ..bindUniform(p.softenInfo, host.emplace(_infoBytes))
          ..draw(3);
    }
  }

  static const steps = 3;

  /// Readies the light for frame [f], drawing the light map into [buffers]
  /// when it has to be made again, which where frames are [heavy] waits a
  /// little for lighter ones. True when it is behind the tiles and waits its
  /// turn.
  @apart
  bool update(
    GpuDevice device,
    List<gpu.CommandBuffer> buffers,
    RenderFrame f,
    Float64List clip, {
    bool heavy = false,
  }) {
    final RenderFrame(:view, :sheet, :origin) = f;
    final look = sheet.look!;
    if (_seen case final seen? when !seen.sameCamera(view)) {
      _moved
        ..reset()
        ..start();
    }
    _seen = view;
    _slow = _sinceLast.elapsedMilliseconds > _slowMs;
    _sinceLast
      ..reset()
      ..start();
    _world = view.worldSize;
    _originX = origin.dx;
    _originY = origin.dy;
    _perMetre = perMetreAt(view);

    final span = 1000 / _world;
    final half =
        math.pow(2, (math.log(span) / math.ln2 * 2).ceil() / 2) as double;
    final turn = view.bearing * math.pi / 180;
    final ahead = math.sin(view.pitch * math.pi / 180) * half;
    final fx = math.sin(turn) * ahead, fy = -math.cos(turn) * ahead;
    // The far square goes only as far ahead as buildings stand, so that it
    // moves little as the map turns.
    final reach = f.farBuildings?.reach.distance ?? 0;
    final past = reach > 0
        ? (reach / _world / half - _farther + 1.5).clamp(0.5, 3.0)
        : 3.0;
    _near.want(
      view.centerX + fx * 0.35,
      view.centerY + fy * 0.35,
      half,
      step: 0.5 * half,
      off: 0.4 * half,
    );
    _far.want(
      view.centerX + fx * past,
      view.centerY + fy * past,
      half * _farther,
      step: half,
      off: half,
    );

    final (sx, sy, sz) = sheet.light.direction(view.bearing);
    final length = math.sqrt(sx * sx + sy * sy + sz * sz);
    final sun = (sx / length, sy / length, sz / length);

    final layers = [
      for (final e in sheet.extrusions)
        if (f.looksAfter(e) && f.shows(e)) e,
    ];
    final tiles = <TileDraw, int>{
      for (final source in {
        for (final e in layers) sheet.buckets[e.bucket].source,
      })
        for (final all in [f.ideal, f.fallback, f.farBuildings?.tiles])
          if (all != null)
            for (final d in all[source])
              if (d.tile.extrusions.isNotEmpty &&
                  _reaches(d, _far, _far.wanted) &&
                  device.drawn(d) != null)
                d: source,
    };
    _bare.clear();
    for (final source in {
      for (final e in layers) sheet.buckets[e.bucket].source,
    }) {
      for (final all in [f.ideal, f.fallback]) {
        for (final d in all[source]) {
          if (d.tile.extrusions.isEmpty && !d.tile.wantsBuildings) {
            _bare.add((d.tile.id, _heldAs(d, source, sheet)));
          }
        }
      }
    }
    _coming.clear();
    if (f.before case final before? when before.mix < 1) {
      _toCome = 1 - before.mix;
      for (final all in [f.ideal, f.fallback, ?f.farBuildings?.tiles]) {
        _coming.addAll([for (final d in before.bareUnder(all)) d.tile]);
      }
    }
    bytes = 0;
    _left = _leave();
    final maps = _left > 0 && width > 0 && tiles.isNotEmpty;
    _idle = maps ? 0 : _idle + 1;
    if (_left <= 0 || _idle > 60) _letGo();
    _find(f, clip, tiles, sheet);
    if (maps && casts) {
      final before = made;
      _remake(device, buffers, layers, tiles, sheet, sun, heavy: heavy);
      f.stats.shadowsDrawn += made - before;
    }
    _mapped = maps && _squares.every((s) => s.there);
    // The light map holds the buildings at their full height, so the shade of
    // those that rise comes in as they near it.
    final sunk = _mapped ? _sunk(tiles.keys) : 0.0;
    if (sunk != null) _waits = 1 - (1 - sunk) * (1 - sunk);
    _write(look, sun, f, clip);
    return maps &&
        (!casts ||
            _making != null ||
            _squares.any((s) => _behind(device, s, tiles, sheet)));
  }

  /// Makes what is behind of the light map again: one of its squares at a
  /// time, over two frames, and both at once where the sun has moved.
  void _remake(
    GpuDevice device,
    List<gpu.CommandBuffer> buffers,
    List<ExtrusionLayer> layers,
    Map<TileDraw, int> tiles,
    StyleSheet sheet,
    (double, double, double) sun, {
    required bool heavy,
  }) {
    final all = _cast != null && sun != _sun;
    _sun = sun;
    if (all) _making = null;
    var done = false;
    if (_making case final making?) {
      _making = null;
      if (identical(making.sheet, sheet) &&
          !(_slow && making.next.held.keys.any(_gone.contains))) {
        _finish(device, buffers, layers, making, sun);
        if (!_slow) return;
        done = true;
      }
    }
    for (final square in _inTurn()) {
      final moved = all || square.made != square.wanted;
      final gone = square.held.keys.any(_gone.contains);
      if (!all) {
        if (done && !gone) return;
        if (!_behind(device, square, tiles, sheet)) continue;
        if (!moved && !gone && square.clock.elapsedMilliseconds <= remakesMs) {
          continue;
        }
        if (heavy && !gone) {
          _putOff.start();
          if (_putOff.elapsedMilliseconds <= remakesMs) return;
        }
      }
      _putOff
        ..stop()
        ..reset();
      final next = _Square(far: square.far)
        ..made = square.wanted
        ..held = square.held
        ..rising = square.rising;
      if (!moved) next.reached = square.reached;
      final drawn = _withHeld(device, next, tiles, sheet);
      final held = {
        for (final MapEntry(key: d, value: source) in drawn.entries)
          d.tile: _heldAs(d, source, sheet),
      };
      final rising = {
        for (final d in drawn.keys)
          if (_sunkOf(d) > 0) d.tile,
      };
      final part = moved ? _Square.whole : _changed(next, held, rising);
      next
        ..held = held
        ..rising = rising;
      if (part.isEmpty) {
        square.take(next);
        continue;
      }
      if (const bool.fromEnvironment('VMAP_LIGHT_LOG')) {
        // ignore: avoid_print
        print(
          'light map ${made + 1}, ${square.far ? 'far' : 'near'} '
          'from ${drawn.length} tiles in $part',
        );
      }
      final making = (next: next, of: square, part: part, sheet: sheet);
      _begin(device, buffers, layers, making);
      if (!all && !_cutShort && !(_slow && gone)) {
        _making = making;
        return;
      }
      _finish(device, buffers, layers, making, sun);
      if (!all) {
        _cutShort = false;
        if (!_slow) return;
        done = true;
      }
    }
  }

  /// The part of [square] that the buildings which came or went with [held], or
  /// stopped rising with [rising], reach, and what their shade is blurred over.
  Rect _changed(
    _Square square,
    Map<LoadedTile, _Held> held,
    Set<LoadedTile> rising,
  ) {
    var all = Rect.zero;
    void take(LoadedTile tile, _Held at) {
      final (:x, :y, :span) = square.made;
      final sun = _sun!, metre = _perMetre / _world / span;
      final left = (at.left - x) / span, top = (at.top - y) / span;
      final unit = at.size / tileExtent / span;
      final leanX = -sun.$1 / sun.$3 * metre, leanY = -sun.$2 / sun.$3 * metre;
      const stride = BuiltExtrusion.partStride;
      for (final e in tile.extrusions) {
        final parts = e.parts;
        if (parts.isEmpty) all = _Square.whole;
        for (var p = 4; p < parts.length; p += stride) {
          final foot = Rect.fromLTRB(
            left + parts[p] * unit,
            top + parts[p + 1] * unit,
            left + parts[p + 2] * unit,
            top + parts[p + 3] * unit,
          );
          final tall = parts[p + 4];
          final reach = foot
              .expandToInclude(foot.shift(Offset(leanX * tall, leanY * tall)))
              .intersect(_Square.whole);
          if (reach.width <= 0 || reach.height <= 0) continue;
          all = all.isEmpty ? reach : all.expandToInclude(reach);
        }
      }
    }

    for (final MapEntry(key: tile, value: at) in held.entries) {
      if (!square.held.containsKey(tile) ||
          square.rising.contains(tile) != rising.contains(tile)) {
        take(tile, at);
      }
    }
    for (final MapEntry(key: tile, value: at) in square.held.entries) {
      if (!held.containsKey(tile)) take(tile, at);
    }
    if (all.isEmpty) return Rect.zero;
    return all.inflate(2 * _blurOf(square)).intersect(_Square.whole);
  }

  /// How far the light map is blurred at most in [square].
  double _blurOf(_Square square) =>
      45 * _perMetre / _world / square.made.span + 8 / (width / 2);

  /// Whether [square] is not where it should be, or lacks some of [tiles] or
  /// what is rising of them.
  bool _behind(
    GpuDevice device,
    _Square square,
    Map<TileDraw, int> tiles,
    StyleSheet sheet,
  ) {
    if (square.made != square.wanted) return true;
    for (final MapEntry(key: d, value: source) in tiles.entries) {
      if (!_isIn(device, square, d)) continue;
      if (_sunkOf(d) > 0 && !square.rising.contains(d.tile)) return true;
      if (!_holds(square, d, source, sheet)) return true;
    }
    if (_gone.isNotEmpty && square.held.keys.any(_gone.contains)) return true;
    if (_bare.isEmpty) return false;
    for (final MapEntry(key: tile, value: held) in square.held.entries) {
      if (_isBared(tile, held) && !tiles.keys.any((d) => d.tile == tile)) {
        return true;
      }
    }
    return false;
  }

  /// The tiles the light map holds, or will hold with what is being made of it,
  /// whose buildings in view are not drawn and not all replaced by others:
  /// their shade would lie on bare ground.
  final Set<LoadedTile> _gone = {};

  /// How much of the screen's middle they are looked for in: at its edges
  /// tiles come and go as the map turns.
  static const _middle = 0.85;
  static final Float32List _whole = Float32List.fromList([
    0,
    0,
    tileExtent,
    tileExtent,
    500,
  ]);
  final Float64List _inside = Float64List(16);

  void _find(
    RenderFrame f,
    Float64List clip,
    Map<TileDraw, int> tiles,
    StyleSheet sheet,
  ) {
    _gone.clear();
    final all = [for (final s in _squares) s.held, ?_making?.next.held];
    if (all.every((held) => held.isEmpty)) return;
    final drawn = {for (final d in tiles.keys) d.tile};
    late final own = [
      for (final MapEntry(key: d, value: source) in tiles.entries)
        _heldAs(d, source, sheet),
    ];
    final reach = f.farBuildings?.reach.distance ?? 0;
    final eye = f.view.eye;
    final inside = _inside..setAll(0, clip);
    for (var i = 0; i < 16; i += 4) {
      inside[i] /= _middle;
      inside[i + 1] /= _middle;
    }
    for (final holds in all) {
      for (final MapEntry(key: tile, value: held) in holds.entries) {
        if (drawn.contains(tile) || tile.extrusions.isEmpty) continue;
        if (_gone.contains(tile)) continue;
        final d = _drawOf(tile, held), unit = d.size / tileExtent;
        _sight.through(
          inside,
          left: d.left,
          top: d.top,
          scale: unit,
          perMetre: _perMetre,
        );
        // Their shade ends with the buildings.
        if (reach > 0) {
          _sight.within(
            (eye.x - _originX - d.left) / unit,
            (eye.y - _originY - d.top) / unit,
            reach * 0.8 / unit,
          );
        }
        if (!_sight.reaches(_whole, 0)) continue;
        final over = [
          for (final o in own)
            if (_covers(o, held)) o,
        ];
        if (tile.extrusions.any((e) => _standsBare(e, held, over))) {
          _gone.add(tile);
        }
      }
    }
  }

  /// Whether a building of [e], in a tile [held], is in [_sight] and none of
  /// [over] has its ground.
  bool _standsBare(BuiltExtrusion e, _Held held, List<_Held> over) {
    final parts = e.parts;
    if (over.isEmpty || parts.isEmpty) {
      return over.isEmpty && (_parts..look(e, _sight)).runs.isNotEmpty;
    }
    double at(double v) => (v / tileExtent).clamp(0.001, 0.999) * held.size;
    for (var p = 4; p < parts.length; p += BuiltExtrusion.partStride) {
      if (!_sight.reaches(parts, p)) continue;
      final left = held.left + at(parts[p]), top = held.top + at(parts[p + 1]);
      final right = held.left + at(parts[p + 2]);
      final bottom = held.top + at(parts[p + 3]);
      for (final (x, y) in [
        ((left + right) / 2, (top + bottom) / 2),
        (left, top),
        (right, top),
        (left, bottom),
        (right, bottom),
      ]) {
        if (!over.any(
          (o) =>
              x >= o.left &&
              x <= o.left + o.size &&
              y >= o.top &&
              y <= o.top + o.size,
        )) {
          return true;
        }
      }
    }
    return false;
  }

  /// The squares in the order they are made in: first one that is not there,
  /// as no shade shows without it, then one that holds what is [_gone], and
  /// then the one made longer ago: where frames are slow and each brings
  /// tiles, the near one is behind in every frame.
  List<_Square> _inTurn() {
    int turn(_Square s) => !s.there
        ? 0
        : s.held.keys.any(_gone.contains)
        ? 1
        : 2;
    final near = turn(_near), far = turn(_far);
    final farFirst =
        far < near ||
        far == near && far > 0 && _far.clock.elapsed > _near.clock.elapsed;
    return farFirst ? [_far, _near] : _squares;
  }

  /// Whether [a] and [b] are of one source and share ground.
  static bool _covers(_Held a, _Held b) {
    final (across, down) = _shared(a, b);
    return a.source == b.source &&
        across > b.size * 1e-3 &&
        down > b.size * 1e-3;
  }

  /// The tiles in view that have no buildings.
  final List<(TileId, _Held)> _bare = [];

  /// Whether one of [_bare] took the place of [tile], whose buildings are
  /// [held], with its own data and not a part of the same.
  bool _isBared(LoadedTile tile, _Held held) => _bare.any((bare) {
    final (id, at) = bare;
    if (at.source != held.source) return false;
    if (at.deep && held.deep && id != tile.id) return false;
    final (across, down) = _shared(at, held);
    return across > held.size * 1e-3 && down > held.size * 1e-3;
  });

  _Held _heldAs(TileDraw d, int source, StyleSheet sheet) {
    final from = sheet.sources[source];
    return (
      left: (d.left + _originX) / _world,
      top: (d.top + _originY) / _world,
      size: d.size / _world,
      source: source,
      deep:
          d.tile.id.z >= (from.maxZoom ?? from.defaultMaxZoom) &&
          !sheet.stateBuiltSources.contains(source),
    );
  }

  /// Whether [square] has the buildings of [d], from its own tile or, past
  /// the zoom its source has tiles to, from those of other sizes cut from the
  /// same one.
  bool _holds(_Square square, TileDraw d, int source, StyleSheet sheet) {
    if (square.held.containsKey(d.tile)) return true;
    final own = _heldAs(d, source, sheet);
    if (!own.deep) return false;
    var left = own.size * own.size * 0.999;
    for (final MapEntry(key: tile, value: held) in square.held.entries) {
      if (!held.deep || held.source != source) continue;
      if (!identical(tile.sheet, d.tile.sheet)) continue;
      if (tile.id == d.tile.id) return false;
      final (across, down) = _shared(own, held);
      if (across > 0 && down > 0) left -= across * down;
    }
    return left <= 0;
  }

  static (double, double) _shared(_Held a, _Held b) => (
    math.min(a.left + a.size, b.left + b.size) - math.max(a.left, b.left),
    math.min(a.top + a.size, b.top + b.size) - math.max(a.top, b.top),
  );

  /// Those of [tiles] in [square], and those it holds that are out of view but still
  /// there, so that a map turning about does not make it again for each tile
  /// that comes back.
  Map<TileDraw, int> _withHeld(
    GpuDevice device,
    _Square square,
    Map<TileDraw, int> tiles,
    StyleSheet sheet,
  ) {
    final all = {
      for (final MapEntry(key: d, value: source) in tiles.entries)
        if (_isIn(device, square, d)) d: source,
    };
    if (square.held.isEmpty) return all;
    final inView = {for (final d in tiles.keys) d.tile};
    final own = [
      for (final MapEntry(key: d, value: source) in tiles.entries)
        _heldAs(d, source, sheet),
    ];
    for (final MapEntry(key: tile, value: held) in square.held.entries) {
      if (inView.contains(tile) || !identical(tile.sheet, sheet)) continue;
      if (square.rising.contains(tile) || tile.extrusions.isEmpty) continue;
      if (_gone.contains(tile) || _isBared(tile, held)) continue;
      if (own.any((o) => _covers(o, held))) continue;
      final d = _drawOf(tile, held);
      if (_isIn(device, square, d) && device.drawn(d) != null) {
        all[d] = held.source;
      }
    }
    return all;
  }

  TileDraw _drawOf(LoadedTile tile, _Held held) => TileDraw(
    tile,
    held.left * _world - _originX,
    held.top * _world - _originY,
    held.size * _world,
  );

  /// The tiles whose buildings come in with a fade where none stood, and how
  /// much of them is not there yet. They stand whole, but their shade has to
  /// wait as that of rising ones does.
  final Set<LoadedTile> _coming = {};
  double _toCome = 0;

  double _sunkOf(TileDraw d) =>
      _coming.contains(d.tile) ? math.max(d.sunk, _toCome) : d.sunk;

  /// How far the buildings that rose as the light map was made are still
  /// sunk, in their own tiles or those of [tiles] that took their place, or
  /// null when all have left before the map was made again.
  double? _sunk(Iterable<TileDraw> tiles) {
    if (_squares.every((s) => s.rising.isEmpty)) return 0;
    double? most;
    for (final d in tiles) {
      if (_squares.any(
        (s) =>
            s.rising.contains(d.tile) ||
            !s.held.containsKey(d.tile) &&
                s.rising.any((t) => t.id.overlaps(d.tile.id)),
      )) {
        most = math.max(most ?? 0, _sunkOf(d));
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
    _sun = null;
    for (final square in _squares) {
      square.letGo();
    }
  }

  void _letGoAtRest() {
    final left = _moved.isRunning ? _lingers - _moved.elapsed : Duration.zero;
    if (left > Duration.zero) {
      _made = Timer(left, _letGoAtRest);
    } else {
      _cutShort = _making != null;
      _letGoMaking();
    }
  }

  /// Lets go of what only making the maps takes. On native the depth stays
  /// as long as [_cast], whose framebuffer Impeller keeps with it on Vulkan.
  void _letGoMaking() {
    _made?.cancel();
    _made = null;
    _making = null;
    final drop = [?_top?.texture, if (kIsWeb) ?_depth];
    _top = null;
    if (kIsWeb) _depth = null;
    if (drop.isNotEmpty) gpu.forgetFramebuffers(drop: drop);
  }

  /// Whether the light map's textures are there.
  bool get hasMaps => _cast != null;

  /// Whether what the light map is made with is there.
  bool get hasMaking => _top != null;

  /// Whether what stands in [d], or its shadow, is in [square] as it was made.
  bool _isIn(GpuDevice device, _Square square, TileDraw d) =>
      square.reached[d.tile] ??=
          _reaches(d, square, square.made) && _castsInto(device, square, d);

  bool _castsInto(GpuDevice device, _Square square, TileDraw d) {
    final data = device.drawn(d);
    if (data == null) return false;
    _lookOnto(square, d, _sun);
    return data.buildings.any(
      (b) => (_parts..look(b.extrusion, _sight)).runs.isNotEmpty,
    );
  }

  /// Aims [_sight] at [square] over [d], and writes where it lies there to
  /// [_info] with how its buildings lean away from [sun], if at all.
  void _lookOnto(
    _Square square,
    TileDraw d,
    (double, double, double)? sun, [
    Rect onto = _Square.whole,
  ]) {
    final (:x, :y, :span) = square.made;
    final left = ((d.left + _originX) / _world - x) / span;
    final top = ((d.top + _originY) / _world - y) / span;
    final unit = d.size / tileExtent / _world / span;
    _info
      ..[0] = left
      ..[1] = top
      ..[2] = unit
      ..[3] = _perMetre / _world / span
      ..[4] = sun == null ? 0 : sun.$1 / sun.$3
      ..[5] = sun == null ? 0 : sun.$2 / sun.$3
      ..[6] = d.sunk > 0 ? 1 : 0
      ..[7] = 0;
    _sight.down(
      onto: onto,
      left: left,
      top: top,
      unit: unit,
      leanX: -_info[4] * _info[3],
      leanY: -_info[5] * _info[3],
    );
  }

  /// Whether [d]'s buildings or their shadows may reach into [square] at
  /// [place].
  bool _reaches(TileDraw d, _Square square, _Place place) {
    final (:x, :y, :span) = place;
    // Shadows are as long everywhere, and the near square is smaller.
    final edge = square.far ? 1.1 : 1.6;
    final left = ((d.left + _originX) / _world - x) / span;
    final top = ((d.top + _originY) / _world - y) / span;
    final size = d.size / _world / span;
    return left < edge &&
        top < edge &&
        left + size > -edge &&
        top + size > -edge;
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
    keeps: true,
  );

  static gpu.Texture _texture(int width, int height, gpu.PixelFormat format) =>
      makeTexture(gpu.StorageMode.devicePrivate, width, height, format: format);

  /// Draws what is made as seen from straight above, which no frame reads.
  @apart
  void _begin(
    GpuDevice device,
    List<gpu.CommandBuffer> buffers,
    List<ExtrusionLayer> layers,
    ({_Square next, _Square of, Rect part, StyleSheet sheet}) making,
  ) {
    _cast ??= _heightMap(device);
    _top ??= _heightMap(device);
    _soft ??= PassTarget(
      _texture(_softWidth, _softWidth, gpu.PixelFormat.r8g8b8a8UNormInt),
      keeps: true,
    );
    _made?.cancel();
    _made = Timer(_lingers, _letGoAtRest);
    _drawHeights(
      device,
      buffers,
      layers,
      making.next,
      making.part,
      _top!,
      null,
    );
  }

  /// Draws what is made as the sun sees it and the soft map from both, and
  /// has frames read it from now on.
  @apart
  void _finish(
    GpuDevice device,
    List<gpu.CommandBuffer> buffers,
    List<ExtrusionLayer> layers,
    ({_Square next, _Square of, Rect part, StyleSheet sheet}) making,
    (double, double, double) sun,
  ) {
    final (:next, :of, :part, sheet: _) = making;
    _drawHeights(device, buffers, layers, next, part, _cast!, sun);
    _soften(device, buffers, next, _within(next, part), sun);
    of.take(next);
    made++;
  }

  /// What of [square] can be blurred from [part] of it alone.
  Rect _within(_Square square, Rect part) {
    final blur = _blurOf(square), whole = _Square.whole;
    return Rect.fromLTRB(
      part.left > whole.left ? part.left + blur : part.left,
      part.top > whole.top ? part.top + blur : part.top,
      part.right < whole.right ? part.right - blur : part.right,
      part.bottom < whole.bottom ? part.bottom - blur : part.bottom,
    );
  }

  /// About how many indices more cost as little as one more draw does.
  static const _aDraw = 2000;

  /// Draws how high the buildings of [square] stand into [part] of it in
  /// [into], as [sun] sees them or without it from straight above.
  void _drawHeights(
    GpuDevice device,
    List<gpu.CommandBuffer> buffers,
    List<ExtrusionLayer> layers,
    _Square square,
    Rect part,
    PassTarget into,
    (double, double, double)? sun,
  ) {
    final GpuDevice(pipelines: p, :host) = device;
    final commands = gpu.gpuContext.createCommandBuffer();
    buffers.add(commands);
    const side = width ~/ 2;
    final x = square.far ? side : 0;
    final pass = into.begin(commands)
      ..setViewport(gpu.Viewport(x: x, y: 0, width: side, height: side))
      ..setScissor(_pixelsOf(part, x, 0, side));
    _clear(device, pass);
    _castPass(p, pass);
    final buckets = {for (final l in layers) l.bucket};
    for (final MapEntry(key: tile, value: held) in square.held.entries) {
      final d = _drawOf(tile, held)
        ..sunk = square.rising.contains(tile) ? 1 : 0;
      final data = device.drawn(d);
      if (data == null) continue;
      _lookOnto(square, d, sun, part);
      var bound = false;
      for (final b in data.buildings) {
        final e = b.extrusion;
        if (!buckets.contains(e.bucket)) continue;
        // Seen from straight above, a wall is nothing.
        _parts.look(e, _sight, roofs: sun == null, over: _aDraw);
        if (_parts.runs.isEmpty) continue;
        if (!bound) {
          bound = true;
          pass.bindUniform(p.castInfo, host.emplace(_infoBytes));
        }
        b.draw(pass, data, _parts);
        bytes += _parts.vertices * GpuDevice.castVertexBytes;
      }
    }
  }

  /// The pixels of [part] of a square [side] of them wide with its corner at
  /// [x], [y].
  static gpu.Scissor _pixelsOf(Rect part, int x, int y, int side) {
    int at(double v) => ((v + 1) / 2 * side).round().clamp(0, side);
    final left = at(part.left), top = at(part.top);
    return gpu.Scissor(
      x: x + left,
      y: y + top,
      width: at(part.right) - left,
      height: at(part.bottom) - top,
    );
  }

  /// Zeroes the part of the light map [pass] is held to: the pass keeps what
  /// is in the other.
  static void _clear(GpuDevice device, gpu.RenderPass pass) {
    final p = device.pipelines;
    pass
      ..bindPipeline(p.stencil)
      ..setCullMode(gpu.CullMode.none)
      ..setColorBlendEnable(false)
      ..setDepthWriteEnable(false)
      ..setDepthCompareOperation(gpu.CompareFunction.always)
      ..setStencilConfig(gpu.StencilConfig())
      ..bindVertexBuffer(
        gpu.BufferView(p.quad, offsetInBytes: 0, lengthInBytes: 48),
      )
      ..bindUniform(
        p.stencilFrame,
        device.host.emplace(FrameBlocks.wholeScreen),
      )
      ..draw(6)
      ..clearBindings();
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
    _Square square,
    Rect part,
    (double, double, double) sun,
  ) {
    final GpuDevice(pipelines: p, :host) = device;
    final commands = gpu.gpuContext.createCommandBuffer();
    buffers.add(commands);
    final cast = _cast!.texture, top = _top!.texture;
    final pass = _softPass(p, _soft!.begin(commands), cast, top);
    const quarter = _softWidth ~/ 2;
    final far = square.far, span = square.made.span;
    for (final low in const [false, true]) {
      final x = far ? quarter : 0, y = low ? quarter : 0;
      _info
        ..[0] = !low
            ? 0
            : square.rising.isEmpty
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
        ..setScissor(_pixelsOf(part, x, y, quarter))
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
    final (x: nearX, y: nearY, span: near) = _near.made;
    final (x: farX, y: farY, span: far) = _far.made;
    final metre = _perMetre / _world / near;
    final hazy = _hazy = look.hazeAt(view.pitch);
    final risen = f.standing * f.standing * f.shown;
    _look.setAll(0, [
      sun.$1, sun.$2, sun.$3, look.shadow * risen * _left, //
      ...look.sun, metre,
      ...look.sky, look.occlusion * risen * _left,
      ...look.bounce, _waits,
      haze.r, haze.g, haze.b, hazy,
      look.hazeFrom, look.hazeTo, 1 / 900,
      (f.farBuildings?.reach.distance ?? 0) / view.cameraToCenterDistance,
      near / far,
      (nearX - farX) / far,
      (nearY - farY) / far,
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
    final perPixel = 1 / _world / near;
    final offX = (_originX / _world - nearX) / near;
    final offY = (_originY / _world - nearY) / near;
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
      );
    bindGround(device, pass);
    pass
      ..draw(6)
      ..clearBindings();
  }

  void bindGround(GpuDevice device, gpu.RenderPass pass) {
    final p = device.pipelines;
    pass.bindUniform(p.lightScreen, device.host.emplace(_screenBytes));
    _bindMaps(device, pass, look: p.lightLook, soft: p.lightSoft);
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
    final (:x, :y, :span) = _near.made;
    out
      ..[at] = ((d.left + _originX) / _world - x) / span
      ..[at + 1] = ((d.top + _originY) / _world - y) / span
      ..[at + 2] = unit / _world / span
      ..[at + 3] = unit / _perMetre;
  }
}
