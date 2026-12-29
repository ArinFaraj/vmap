import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb, visibleForTesting;

import 'gpu_shim/gpu.dart' as gpu;

import '../tiles/extrusion.dart';
import '../tiles/gpu_stream.dart';
import '../render/map_renderer.dart';
import '../tiles/tiles.dart';
import '../trace.dart';
import 'parts_in_view.dart';

/// Frames the GPU may still be reading while the next one is written.
const framesInFlight = 4;

/// Uniform data for the frames the GPU may still be reading, in host
/// visible blocks reused frame after frame. Flutter's HostBuffer checks a
/// block's room without the write's length and never reuses a block it
/// added (flutter/flutter#186526, #192392). The blocks are typed buffers,
/// so on the web each write reaches WebGL as the floats it is.
class UniformArena {
  UniformArena({int blockBytes = 256 << 10})
    : _blockBytes = kIsWeb ? _webBlockBytes : blockBytes;

  final int _blockBytes;

  /// Small on the web: ANGLE copies a whole buffer that draws not yet sent
  /// to the GPU still read when it is written again, which with 1 MB
  /// blocks cost Chrome on Metal 15 ms a frame.
  static const _webBlockBytes = 16 << 10;
  final List<List<gpu.DeviceBuffer>> _blocks = [
    for (var i = 0; i < framesInFlight; i++) [],
  ];
  late final int _align = math.max(
    16,
    gpu.gpuContext.minimumUniformByteAlignment,
  );
  int _frame = 0, _block = 0, _offset = 0;

  /// The bytes written since the last [reset].
  int written = 0;

  void reset() {
    written = 0;
    _frame = (_frame + 1) % framesInFlight;
    _block = 0;
    _offset = 0;
  }

  /// Writes [bytes] at the next aligned place.
  ///
  /// A uniform block written in part is still bound at its whole declared
  /// size, [boundBytes], so the write lands where the buffer has that much
  /// left. The next write follows the bytes written, inside that range: a
  /// shader given a block written in part must read no further than
  /// [bytes], and a frame's blocks then fill a few buffers instead of one
  /// for every four.
  gpu.BufferView emplace(ByteData bytes, {int boundBytes = 0}) {
    final length = bytes.lengthInBytes;
    assert(boundBytes == 0 || boundBytes >= length);
    final kept = math.max(length, boundBytes);
    var at = (_offset + _align - 1) ~/ _align * _align;
    final blocks = _blocks[_frame];
    if (blocks.isEmpty || at + kept > _blockBytes) {
      if (blocks.isNotEmpty) _block++;
      at = 0;
    }
    while (blocks.length <= _block) {
      blocks.add(gpu.createUniformBuffer(math.max(_blockBytes, kept)));
    }
    final buffer = blocks[_block];
    gpu.writeGeometryData(
      buffer,
      bytes.offsetInBytes % 4 == 0 && length % 4 == 0
          ? bytes.buffer.asFloat32List(bytes.offsetInBytes, length ~/ 4)
          : bytes,
      destinationOffsetInBytes: at,
    );
    _offset = at + length;
    written += length;
    return gpu.BufferView(buffer, offsetInBytes: at, lengthInBytes: length);
  }
}

/// Host visible memory in slabs, handed out in ranges, so a tile on its
/// way to the GPU rarely makes the driver allocate: an allocation stalls
/// the frame that asks, about a millisecond for every 2 MB on a phone. A
/// range given back waits until every frame submitted before it has
/// finished on the GPU, which may still read it, before it is handed out
/// again. A slab that stays empty is let go. Indices come from slabs of their own: WebGL never lets a buffer
/// that has held indices hold vertices.
class GpuHeap {
  /// Where WebGL would wait on the GPU to write a range of a buffer frames
  /// still draw from, each tile has buffers of its own instead.
  static const _slabBytes = gpu.geometryInOwnBuffers ? 0 : 4 << 20;
  static const align = 256;

  /// The most slabs are added for ahead of need.
  static const capBytes = 256 << 20;

  /// Past the first of these many bytes, tiles out of view give their room
  /// back until the second are used. One let go is built again when it
  /// shows. On a desktop this is room for a whole cache of city tiles. A
  /// phone shares its memory with the system: five screens of New York take
  /// 160 MB, and the one on screen under 40. There a tile also gives its
  /// room back after being out of view for the third in frames, half a
  /// minute at 120 a second.
  static ({int most, int kept, int? frames}) get idleLimits =>
      !kIsWeb &&
          (defaultTargetPlatform == TargetPlatform.android ||
              defaultTargetPlatform == TargetPlatform.iOS)
      ? (most: 96 << 20, kept: 80 << 20, frames: 3600)
      : (most: 192 << 20, kept: 128 << 20, frames: null);

  /// Free room kept ahead of what uploads ask for.
  static const _headroom = 4 << 20;

  final List<_Slab> _slabs = [];
  final List<_Slab> _indexSlabs = [];
  final List<(GpuRange, int)> _given = [];
  int used = 0;
  int _oversize = 0;

  /// The tiles holding room here, each until it is disposed.
  final Set<TileGpu> tiles = Set.identity();

  /// The renderer's paint count, which a tile's last draw is stamped with.
  int frame = 0;

  /// Frames handed to the GPU, and frames it has finished.
  int submitted = 0, completed = 0;

  int get _total =>
      (_slabs.length + _indexSlabs.length) * _slabBytes + _oversize;

  /// Adds a slab while free room is short, one a frame, so uploads find
  /// room without allocating.
  void topUp() {
    _release();
    if (_slabBytes == 0) return;
    if (_total - used < _headroom && _total + _slabBytes <= capBytes) {
      _slabs.add(_Slab(_create(_slabBytes, indices: false), _slabBytes));
    }
  }

  Timer? _tidying;
  static const _tidies = Duration(seconds: 2);

  /// Lets go of the slabs that were empty since the last time, but for the
  /// room [topUp] keeps ahead.
  void _tidy() {
    _tidying = null;
    _release();
    var spare = _total - used - _headroom;
    for (final slabs in [_indexSlabs, _slabs]) {
      slabs.removeWhere((slab) {
        if (!slab.empty) return slab.rests = false;
        if (!slab.rests) {
          slab.rests = true;
          return false;
        }
        if (spare < _slabBytes) return false;
        spare -= _slabBytes;
        return true;
      });
    }
    if (_given.isNotEmpty ||
        spare >= _slabBytes &&
            (_slabs.any((s) => s.rests) || _indexSlabs.any((s) => s.rests))) {
      _tidying = Timer(_tidies, _tidy);
    }
  }

  /// Room in slabs that tiles keep from being let go.
  int get _loose => _total - used - _headroom;

  /// The tiles of [idle] whose going empties slabs that are half free, the
  /// emptiest first, while more than [_mostLoose] lies free between tiles.
  Set<TileGpu> scattered(Iterable<TileGpu> idle) {
    var loose = _loose;
    if (loose <= _mostLoose) return const {};
    final of = <_Slab, List<TileGpu>>{};
    final held = <_Slab, int>{};
    for (final tile in idle) {
      for (final range in tile.ranges) {
        final slab = range._slab;
        if (slab == null) continue;
        of.putIfAbsent(slab, () => []).add(tile);
        held[slab] = (held[slab] ?? 0) + range.size;
      }
    }
    final empties = [
      for (final slab in of.keys)
        if (slab.free >= _slabBytes ~/ 2 &&
            held[slab] == _slabBytes - slab.free)
          slab,
    ]..sort((a, b) => b.free - a.free);
    final going = <TileGpu>{};
    for (final slab in empties) {
      if (loose <= _mostLoose) break;
      loose -= slab.free;
      going.addAll(of[slab]!);
    }
    return going;
  }

  static const _mostLoose = 16 << 20;

  /// [bytes] of room, from the slabs for [indices] or for vertices.
  GpuRange take(int bytes, {bool indices = false}) {
    _release();
    final size = (bytes + align - 1) ~/ align * align;
    final range = _take(size, indices: indices);
    used += size;
    if (range._slab == null) _oversize += size;
    return range;
  }

  GpuRange _take(int size, {required bool indices}) {
    if (size > _slabBytes) {
      return GpuRange._(_create(size, indices: indices), 0, size, null);
    }
    final slabs = indices ? _indexSlabs : _slabs;
    // The fullest with room, so that the others empty and can go.
    slabs.sort((a, b) => a.free - b.free);
    for (final slab in slabs) {
      if (slab.free < size) continue;
      final at = slab.take(size);
      if (at >= 0) return GpuRange._(slab.buffer, at, size, slab);
    }
    final slab = _Slab(_create(_slabBytes, indices: indices), _slabBytes);
    slabs.add(slab);
    return GpuRange._(slab.buffer, slab.take(size), size, slab);
  }

  void give(GpuRange range) {
    used -= range.size;
    _given.add((range, submitted));
    if (_slabBytes > 0) _tidying ??= Timer(_tidies, _tidy);
  }

  void _release() {
    while (_given.isNotEmpty && _given.first.$2 <= completed) {
      final range = _given.removeAt(0).$1;
      final slab = range._slab;
      if (slab == null) {
        _oversize -= range.size;
        gpu.releaseGeometryBuffer(range.buffer);
      } else {
        slab.give(range.offset, range.size);
      }
    }
  }

  /// A buffer of [bytes] for indices or for vertices alone. On the web it
  /// is typed for that one role, so uploads cross to WebGL as the lists
  /// they are instead of byte by byte.
  gpu.DeviceBuffer _create(int bytes, {required bool indices}) =>
      traced('vmap.gpu.alloc', () {
        final made = gpu.createGeometryBuffers(
          indices ? 0 : bytes,
          indices ? bytes : 0,
        );
        return indices ? made.index : made.vertex;
      });

  bool _shrinking = false;

  /// Lets go of the slabs nothing is held in: now, and of those that ranges
  /// given back still keep as soon as the GPU has finished with them, whether
  /// or not another frame is drawn.
  void shrink() {
    _release();
    gpu.DeviceBuffer? gone;
    for (final slabs in [_slabs, _indexSlabs]) {
      for (final slab in slabs) {
        if (slab.empty) gone = slab.buffer;
      }
      slabs.removeWhere((slab) => slab.empty);
    }
    _shrinking = _given.isNotEmpty;
    if (gone != null && !_shrinking) gpu.collectSoon(gone);
  }

  /// Counts a frame the GPU has finished.
  void finished() {
    completed++;
    if (_shrinking) shrink();
  }

  /// The bytes of its slabs and of the ranges too big for one.
  @visibleForTesting
  int get bytes => _total;

  /// Lets go of every slab and range at once. Frames still in flight keep
  /// what they draw from: Impeller's command buffers hold their buffers,
  /// and WebGL keeps a deleted buffer until the draws sent from it finish.
  void clear() {
    _tidying?.cancel();
    _tidying = null;
    for (final (range, _) in _given) {
      if (range._slab == null) gpu.releaseGeometryBuffer(range.buffer);
    }
    _slabs.clear();
    _indexSlabs.clear();
    _given.clear();
    _shrinking = false;
    used = 0;
    _oversize = 0;
  }
}

/// Part of a [GpuHeap] slab, or a buffer of its own when too big for one.
class GpuRange {
  GpuRange._(this.buffer, this.offset, this.size, this._slab);

  final gpu.DeviceBuffer buffer;
  final int offset, size;
  final _Slab? _slab;
}

/// One slab's free ranges, by offset, merged where they touch.
class _Slab {
  _Slab(this.buffer, this._size) : _free = [(0, _size)], free = _size;

  final gpu.DeviceBuffer buffer;
  final int _size;

  /// The bytes free, in one piece or more.
  int free;
  bool get empty => free == _size;

  /// Whether it was empty when the heap last looked.
  bool rests = false;
  final List<(int, int)> _free;

  /// The offset of [size] free bytes, taken, or -1.
  int take(int size) {
    for (var i = 0; i < _free.length; i++) {
      final (at, room) = _free[i];
      if (room < size) continue;
      if (room == size) {
        _free.removeAt(i);
      } else {
        _free[i] = (at + size, room - size);
      }
      free -= size;
      return at;
    }
    return -1;
  }

  void give(int at, int size) {
    free += size;
    var i = 0;
    while (i < _free.length && _free[i].$1 < at) {
      i++;
    }
    _free.insert(i, (at, size));
    if (i + 1 < _free.length && at + size == _free[i + 1].$1) {
      _free[i] = (at, size + _free[i + 1].$2);
      _free.removeAt(i + 1);
    }
    if (i > 0 && _free[i - 1].$1 + _free[i - 1].$2 == at) {
      _free[i - 1] = (_free[i - 1].$1, _free[i - 1].$2 + _free[i].$2);
      _free.removeAt(i);
    }
  }
}

/// Geometry on its way to a [GpuHeap]: its vertices in one range, its
/// indices in another, filled over as many frames as the engine's budget
/// needs.
class _Sending {
  _Sending(this._heap);

  final GpuHeap _heap;
  final List<(TypedData, int)> _vertices = [], _indices = [];
  int _vertexBytes = 0, _indexBytes = 0;
  GpuRange? range, indexRange;

  /// What is left to copy, each with the buffer and offset it goes to, in
  /// order, and how much of the first has gone.
  final List<(TypedData, gpu.DeviceBuffer, int)> _parts = [];
  int _sent = 0;

  static const _piece = 256 * 1024;

  int addVertices(TypedData data) {
    final start = _vertexBytes;
    _vertices.add((data, start));
    _vertexBytes =
        (start + data.lengthInBytes + GpuHeap.align - 1) ~/
        GpuHeap.align *
        GpuHeap.align;
    return start;
  }

  int addIndices(TypedDataList<int> data) {
    final start = _indexBytes;
    if (data.isNotEmpty) _indices.add((data, start));
    _indexBytes += (data.lengthInBytes + 3) ~/ 4 * 4;
    return start;
  }

  void begin() {
    range = _vertexBytes > 0 ? _heap.take(_vertexBytes) : null;
    indexRange = _indexBytes > 0
        ? _heap.take(_indexBytes, indices: true)
        : null;
    _parts.addAll([
      for (final (data, offset) in _vertices)
        (data, range!.buffer, range!.offset + offset),
      for (final (data, offset) in _indices)
        (data, indexRange!.buffer, indexRange!.offset + offset),
    ]);
    _vertices.clear();
    _indices.clear();
  }

  /// Bytes [from] to [to] of [data], as a list of its own element type:
  /// under dart2wasm a byte view over float storage crosses to WebGL a byte
  /// at a time.
  static TypedData _slice(TypedData data, int from, int to) => switch (data) {
    Float32List() => Float32List.sublistView(data, from ~/ 4, to ~/ 4),
    Uint16List() => Uint16List.sublistView(data, from ~/ 2, to ~/ 2),
    Uint32List() => Uint32List.sublistView(data, from ~/ 4, to ~/ 4),
    _ => Uint8List.sublistView(data, from, to),
  };

  bool get done => _parts.isEmpty;

  /// Copies pieces until [clock] passes [deadline], at least one, and
  /// returns [done].
  bool send(Stopwatch clock, int deadline) {
    while (!done) {
      final (source, buffer, at) = _parts.first;
      final n = math.min(_piece, source.lengthInBytes - _sent);
      gpu.writeGeometryData(
        buffer,
        _slice(source, _sent, _sent + n),
        destinationOffsetInBytes: at + _sent,
      );
      buffer.flush(offsetInBytes: at + _sent, lengthInBytes: n);
      _sent += n;
      if (_sent >= source.lengthInBytes) {
        _parts.removeAt(0);
        _sent = 0;
      }
      if (clock.elapsedMicroseconds >= deadline) break;
    }
    return done;
  }

  void dispose() {
    if (range case final range?) _heap.give(range);
    if (indexRange case final range?) _heap.give(range);
    range = indexRange = null;
    _parts.clear();
  }
}

/// A tile on the GPU: its flat layers in ranges of a [GpuHeap], and its
/// buildings in ranges of their own, which come and go apart from them.
/// Drawn once [ready].
class TileGpu implements RendererTileData {
  TileGpu(this.tile, this._heap)
    : stream = tile.gpu,
      drawnFrame = _heap.frame,
      _flat = _Sending(_heap) {
    try {
      if (stream case final stream?) {
        _flat
          ..addVertices(stream.vertices)
          ..addIndices(stream.indices)
          ..begin();
      }
      if (tile.extrusions.isNotEmpty) _hold(tile.extrusions);
    } catch (_) {
      _flat.dispose();
      rethrow;
    }
    _heap.tiles.add(this);
  }

  final LoadedTile tile;
  final GpuHeap _heap;
  final GpuStream? stream;

  /// The renderer's frame this tile was last drawn in, or sent in when it
  /// has not been drawn yet.
  int drawnFrame;
  final _Sending _flat;

  /// The paint the flat layers were last drawn with, and which of the
  /// paints kept in turn it is of.
  TileSlots? paints;
  int paintsKept = -1;

  _Sending? _standing;
  List<BuildingGpu> _held = const [];

  /// The buildings ready to be drawn.
  List<BuildingGpu> get buildings =>
      _standing?.done ?? false ? _held : const [];

  /// The room it holds.
  Iterable<GpuRange> get ranges => [
    ?_flat.range,
    ?_flat.indexRange,
    ?_standing?.range,
    ?_standing?.indexRange,
  ];

  /// Where the flat layers' vertices start in [buffer].
  int get vertexOffset => _flat.range?.offset ?? 0;

  gpu.DeviceBuffer? get buffer => _flat.range?.buffer;

  /// Where the flat layers' indices start in [indexBuffer].
  int get indexOffset => _flat.indexRange?.offset ?? 0;

  gpu.DeviceBuffer? get indexBuffer => _flat.indexRange?.buffer;

  /// The buffers [buildings] are in.
  gpu.DeviceBuffer? get buildingBuffer => _standing?.range?.buffer;
  gpu.DeviceBuffer? get buildingIndexBuffer => _standing?.indexRange?.buffer;

  bool get ready => groundReady && (_standing?.done ?? true);

  /// Whether the flat layers can be drawn, with [buildings] or without.
  bool get groundReady => _flat.done;

  void _hold(List<BuiltExtrusion> extrusions) {
    final sending = _Sending(_heap);
    final at = [
      for (final e in extrusions)
        (e, sending.addVertices(e.vertices), sending.addIndices(e.indices)),
    ];
    try {
      sending.begin();
    } catch (_) {
      sending.dispose();
      rethrow;
    }
    _standing = sending;
    final base = sending.range?.offset ?? 0;
    final indexBase = sending.indexRange?.offset ?? 0;
    _held = [
      for (final (e, vertices, indices) in at)
        BuildingGpu(e, base + vertices, indexBase + indices),
    ];
  }

  /// Copies pieces until [clock] passes [deadline], at least one, and
  /// returns [ready]. Once all of it is copied the tile's own copy is let
  /// go, so its geometry is held once, on the GPU.
  bool send(Stopwatch clock, int deadline) {
    if (!_flat.done) {
      if (!_flat.send(clock, deadline)) return false;
      if (_standing != null && clock.elapsedMicroseconds >= deadline) {
        return false;
      }
    }
    if (!_sendStanding(clock, deadline)) return false;
    stream?.letGo();
    return true;
  }

  bool _sendStanding(Stopwatch clock, int deadline) {
    final standing = _standing;
    if (standing == null || standing.done) return true;
    if (!standing.send(clock, deadline)) return false;
    for (final building in _held) {
      building.extrusion.letGo();
    }
    return true;
  }

  /// Sends [extrusions], the buildings of a tile that came without them, as
  /// [send] does.
  bool sendBuildings(
    List<BuiltExtrusion> extrusions,
    Stopwatch clock,
    int deadline,
  ) {
    if (_standing == null) _hold(extrusions);
    return _sendStanding(clock, deadline);
  }

  @override
  bool dropBuildings() {
    _standing?.dispose();
    _standing = null;
    _held = const [];
    return true;
  }

  @override
  void dispose() {
    _flat.dispose();
    dropBuildings();
    _heap.tiles.remove(this);
  }
}

/// One tile's slots as written at one scale, by segment, and those written
/// at another scale before it.
class TileSlots {
  TileSlots(this.scale, this.gate, int segments, this.next)
    : views = List.filled(segments, null);

  final double scale, gate;
  final List<gpu.BufferView?> views;
  final TileSlots? next;
}

/// One building layer's vertices in a [TileGpu.buildingBuffer], from
/// [offset], and its indices in its index buffer, from [indexOffset].
class BuildingGpu {
  BuildingGpu(this.extrusion, this.offset, this.indexOffset);

  final BuiltExtrusion extrusion;
  final int offset, indexOffset;

  /// The parts of them in view.
  final PartsInView seen = PartsInView();

  /// Draws the [parts] of the buildings of [data] in [pass].
  void draw(gpu.RenderPass pass, TileGpu data, PartsInView parts) {
    final pieces = extrusion.pieces, runs = parts.runs;
    var bound = -1;
    for (var r = 0; r < runs.length; r += 3) {
      final piece = runs[r], count = runs[r + 2];
      if (piece != bound) {
        bound = piece;
        final skipped = pieces[piece * 3] * stride;
        pass.bindVertexBuffer(
          gpu.BufferView(
            data.buildingBuffer!,
            offsetInBytes: offset + skipped,
            lengthInBytes: extrusion.vertexBytes - skipped,
          ),
        );
      }
      pass
        ..bindIndexBuffer(
          gpu.BufferView(
            data.buildingIndexBuffer!,
            offsetInBytes: indexOffset + runs[r + 1] * extrusion.indexSize,
            lengthInBytes: count * extrusion.indexSize,
          ),
          extrusion.indexSize == 2 ? gpu.IndexType.int16 : gpu.IndexType.int32,
        )
        ..drawIndexed(count);
    }
  }

  static const stride = BuiltExtrusion.floatsPerVertex * 4;
}
