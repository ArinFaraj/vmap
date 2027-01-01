import 'dart:collection';
import 'dart:convert';
import 'dart:typed_data';

import 'typed_buffer.dart';

const int mvtPoint = 1;
const int mvtLine = 2;
const int mvtPolygon = 3;

/// One feature of a tile, whatever the tile was read from.
abstract interface class TileFeature {
  int get type;

  Map<String, Object?> allTags(TileLayer layer);

  /// Appends this feature's rings to [out]. A point feature yields one ring
  /// holding every point.
  void readGeometry(GeometrySink out);
}

/// A feature that knows how far along its whole line each of its pieces
/// starts, which `line-gradient` is drawn by.
abstract interface class MeasuredFeature {
  /// For each ring in turn: the share of the whole line that lies before
  /// the ring, and the share one unit of the ring's length is. Null for a
  /// feature that is not a line.
  List<double>? get lineMetrics;
}

/// A feature cut from a tile of a lower zoom.
abstract interface class CutFeature {
  /// How many tiles as wide as this one the tile it was cut from is across.
  int get cut;

  /// Five numbers for each ring before it was cut: its mean corner, x and y in
  /// the units of this tile, and its [housePlace] in those of the tile it was
  /// cut from: x, y and area. Null for a feature that is no polygon.
  List<double>? get middles;
}

abstract interface class TileLayer {
  String get name;
  int get extent;
  List<TileFeature> get features;
}

class MvtTile {
  MvtTile(this.layers);

  final Map<String, MvtLayer> layers;

  /// Reads the layers of a tile, or only those whose name [wants] says so.
  static MvtTile decode(Uint8List bytes, {bool Function(String)? wants}) {
    final layers = <String, MvtLayer>{};
    final r = _Reader(bytes, 0, bytes.length);
    while (r.hasMore) {
      final tag = r.varint();
      if (tag == 26) {
        final len = r.length();
        final end = r.pos + len;
        if (wants == null || wants(MvtLayer._nameIn(bytes, r.pos, end))) {
          final layer = MvtLayer._decode(bytes, r.pos, end);
          layers[layer.name] = layer;
        }
        r.pos = end;
      } else {
        r.skip(tag & 7);
      }
    }
    return MvtTile(layers);
  }
}

class MvtLayer implements TileLayer {
  MvtLayer._(
    this._bytes,
    this.name,
    this.extent,
    this.keys,
    this._ends,
    this.features,
  ) : _values = List.filled(_ends.length ~/ 2, _unread),
      _places = {for (final (i, key) in keys.indexed) key: i};

  final Uint8List _bytes;

  @override
  final String name;
  @override
  final int extent;
  final List<String> keys;
  @override
  final List<MvtFeature> features;

  /// Where each value starts and ends in the tile, and those read so far:
  /// most are names in languages the style never asks for.
  final List<int> _ends;
  final List<Object?> _values;
  static const _unread = Object();

  Object? value(int i) {
    final value = _values[i];
    if (!identical(value, _unread)) return value;
    return _values[i] = _decodeValue(_bytes, _ends[i * 2], _ends[i * 2 + 1]);
  }

  /// Each key's place in [keys].
  final Map<String, int> _places;

  /// Whether a key can be looked up by its place: it is there once, and is
  /// not the name a feature's id goes by.
  late final bool _plain =
      _places.length == keys.length && !_places.containsKey(r'$id');

  int keyIndex(String key) => keys.indexOf(key);

  static String _nameIn(Uint8List bytes, int start, int end) {
    final r = _Reader(bytes, start, end);
    while (r.hasMore) {
      final tag = r.varint();
      if (tag == 10) return r.string();
      r.skip(tag & 7);
    }
    return '';
  }

  static MvtLayer _decode(Uint8List bytes, int start, int end) {
    var name = '';
    var extent = 4096;
    final keys = <String>[];
    final ends = <int>[];
    final features = <MvtFeature>[];
    final r = _Reader(bytes, start, end);
    while (r.hasMore) {
      final tag = r.varint();
      switch (tag) {
        case 10:
          name = r.string();
        case 18:
          final len = r.length();
          features.add(MvtFeature._decode(bytes, r.pos, r.pos + len));
          r.pos += len;
        case 26:
          keys.add(r.string());
        case 34:
          final len = r.length();
          ends
            ..add(r.pos)
            ..add(r.pos + len);
          r.pos += len;
        case 40:
          extent = r.varint();
        default:
          r.skip(tag & 7);
      }
    }
    return MvtLayer._(bytes, name, extent, keys, ends, features);
  }

  static Object? _decodeValue(Uint8List bytes, int start, int end) {
    final r = _Reader(bytes, start, end);
    Object? value;
    while (r.hasMore) {
      final tag = r.varint();
      switch (tag) {
        case 10:
          value = r.string();
        case 21:
          value = r.float32();
        case 25:
          value = r.float64();
        case 32:
          value = r.signed();
        case 40:
          value = r.varint();
        case 48:
          final v = r.varint();
          value = v.isEven ? v ~/ 2 : -((v + 1) ~/ 2);
        case 56:
          value = r.varint() != 0;
        default:
          r.skip(tag & 7);
      }
    }
    return value;
  }
}

/// A feature's properties, each read from the tile when it is asked for.
class _Tags extends MapBase<String, Object?> {
  _Tags(this._layer, this._id, this._pairs);

  final MvtLayer _layer;
  Object? _id;

  /// The places of each property's key and value in the layer.
  final Uint32List _pairs;

  /// Every property, once something needs them all.
  Map<String, Object?>? _all;

  Map<String, Object?> _read() => _all ??= {
    r'$id': ?_id,
    for (var i = 0; i < _pairs.length; i += 2)
      _layer.keys[_pairs[i]]: _layer.value(_pairs[i + 1]),
  };

  int _find(Object? key) {
    final place = _layer._places[key];
    if (place == null) return -1;
    for (var i = _pairs.length - 2; i >= 0; i -= 2) {
      if (_pairs[i] == place) return _pairs[i + 1];
    }
    return -1;
  }

  @override
  Object? operator [](Object? key) {
    if (_all case final all?) return all[key];
    if (key == r'$id') return _id;
    final at = _find(key);
    return at < 0 ? null : _layer.value(at);
  }

  @override
  bool containsKey(Object? key) {
    if (_all case final all?) return all.containsKey(key);
    return key == r'$id' ? _id != null : _find(key) >= 0;
  }

  @override
  void operator []=(String key, Object? value) {
    if (_all == null && key == r'$id' && value != null) {
      _id = value;
    } else {
      _read()[key] = value;
    }
  }

  @override
  Iterable<String> get keys => _read().keys;

  @override
  Object? remove(Object? key) => _read().remove(key);

  @override
  void clear() => _read().clear();
}

class MvtFeature implements TileFeature {
  MvtFeature._(
    this._bytes,
    this.type,
    this.id,
    this._tagsStart,
    this._tagsEnd,
    this._geomStart,
    this._geomEnd,
  );

  final Uint8List _bytes;
  @override
  final int type;

  /// The feature's id in the tile, or null when it has none.
  final int? id;
  final int _tagsStart;
  final int _tagsEnd;
  final int _geomStart;
  final int _geomEnd;

  static MvtFeature _decode(Uint8List bytes, int start, int end) {
    var type = 0;
    int? id;
    var tagsStart = 0;
    var tagsEnd = 0;
    var geomStart = 0;
    var geomEnd = 0;
    final r = _Reader(bytes, start, end);
    while (r.hasMore) {
      final tag = r.varint();
      switch (tag) {
        case 8:
          id = r.varint();
        case 18:
          final len = r.length();
          tagsStart = r.pos;
          tagsEnd = r.pos + len;
          r.pos = tagsEnd;
        case 24:
          type = r.varint();
        case 34:
          final len = r.length();
          geomStart = r.pos;
          geomEnd = r.pos + len;
          r.pos = geomEnd;
        default:
          r.skip(tag & 7);
      }
    }
    return MvtFeature._(
      bytes,
      type,
      id,
      tagsStart,
      tagsEnd,
      geomStart,
      geomEnd,
    );
  }

  /// The value stored under the key at [keyIndex] in [layer], or null.
  Object? tag(MvtLayer layer, int keyIndex) {
    if (keyIndex < 0) return null;
    final r = _Reader(_bytes, _tagsStart, _tagsEnd);
    while (r.hasMore) {
      final k = r.varint();
      final v = r.varint();
      if (k == keyIndex) return layer.value(v);
    }
    return null;
  }

  @override
  Map<String, Object?> allTags(TileLayer layer) {
    layer as MvtLayer;
    var numbers = 0;
    for (var i = _tagsStart; i < _tagsEnd; i++) {
      if (_bytes[i] < 0x80) numbers++;
    }
    final pairs = Uint32List(numbers & ~1);
    final r = _Reader(_bytes, _tagsStart, _tagsEnd);
    for (var i = 0; i < pairs.length; i++) {
      pairs[i] = r.varint();
    }
    final tags = _Tags(layer, id, pairs);
    if (!layer._plain) tags._read();
    return tags;
  }

  @override
  void readGeometry(GeometrySink out) {
    final r = _Reader(_bytes, _geomStart, _geomEnd);
    var x = 0;
    var y = 0;
    final isPoint = type == mvtPoint;
    if (isPoint) out.beginRing();
    while (r.hasMore) {
      final cmd = r.varint();
      final id = cmd & 7;
      final count = cmd >>> 3;
      if (id == 1) {
        for (var i = 0; i < count; i++) {
          final dx = r.varint();
          final dy = r.varint();
          x += _zigzag(dx);
          y += _zigzag(dy);
          if (!isPoint) out.beginRing();
          out.add(x, y);
        }
      } else if (id == 2) {
        for (var i = 0; i < count; i++) {
          final dx = r.varint();
          final dy = r.varint();
          x += _zigzag(dx);
          y += _zigzag(dy);
          out.add(x, y);
        }
      }
    }
    out.end();
  }
}

/// Reusable flat storage for the rings of one feature.
class GeometrySink {
  Float64List coords = Float64List(4096);
  int coordCount = 0;
  final IndexBuffer ringStarts = IndexBuffer(64);

  int get ringCount => ringStarts.length - 1;
  int ringStart(int ring) => ringStarts[ring];
  int ringEnd(int ring) => ringStarts[ring + 1];

  void clear() {
    coordCount = 0;
    ringStarts.length = 0;
  }

  void beginRing() => ringStarts.add(coordCount >> 1);

  void add(int x, int y) => addPoint(real(x), real(y));

  void addPoint(double x, double y) {
    if (coordCount + 2 > coords.length) {
      final grown = Float64List(coords.length * 2)
        ..setRange(0, coordCount, coords);
      coords = grown;
    }
    coords[coordCount++] = x;
    coords[coordCount++] = y;
  }

  void end() => ringStarts.add(coordCount >> 1);
}

/// Written without an exclusive or with a negative number, which comes out
/// unsigned in JavaScript.
@pragma('vm:prefer-inline')
int _zigzag(int v) => (v & 1) == 0 ? v >>> 1 : -(v >>> 1) - 1;

class _Reader {
  _Reader(this.bytes, this.pos, this.end);

  final Uint8List bytes;
  int pos;
  final int end;

  bool get hasMore => pos < end;

  /// The first four bytes by shifting, which is quick, and the rest by
  /// multiplying: a shift keeps only 32 bits in JavaScript.
  int varint() {
    var result = 0;
    for (var shift = 0; shift < 28; shift += 7) {
      final b = bytes[pos++];
      result |= (b & 0x7f) << shift;
      if (b < 0x80) return result;
    }
    var scale = 0x10000000;
    for (var i = 4; i < 10; i++) {
      final b = bytes[pos++];
      result += (b & 0x7f) * scale;
      if (b < 0x80) return result;
      scale *= 128;
    }
    throw const FormatException('A varint runs over ten bytes');
  }

  /// A varint that may be below zero, which takes all ten bytes: read as
  /// how far below, since JavaScript rounds a number that large.
  int signed() {
    if (bytes.length < pos + 10) return varint();
    for (var i = 0; i < 9; i++) {
      if (bytes[pos + i] < 0x80) return varint();
    }
    var below = 0, scale = 1;
    for (var i = 0; i < 9; i++) {
      below += (~bytes[pos++] & 0x7f) * scale;
      scale *= 128;
    }
    pos++;
    return -below - 1;
  }

  /// A length that keeps inside the message being read. A corrupt one
  /// could otherwise step back and read the same bytes forever.
  int length() {
    final n = varint();
    if (n < 0 || n > end - pos) {
      throw const FormatException('A length runs past its message');
    }
    return n;
  }

  String string() {
    final len = length();
    final from = pos, to = pos + len;
    pos = to;
    var plain = len < 64;
    for (var i = from; plain && i < to; i++) {
      plain = bytes[i] < 0x80;
    }
    return plain
        ? String.fromCharCodes(bytes, from, to)
        : utf8.decode(Uint8List.sublistView(bytes, from, to));
  }

  double float32() {
    final v = ByteData.sublistView(
      bytes,
      pos,
      pos + 4,
    ).getFloat32(0, Endian.little);
    pos += 4;
    return v;
  }

  double float64() {
    final v = ByteData.sublistView(
      bytes,
      pos,
      pos + 8,
    ).getFloat64(0, Endian.little);
    pos += 8;
    return v;
  }

  void skip(int wireType) {
    switch (wireType) {
      case 0:
        varint();
      case 1:
        pos += 8;
      case 2:
        final n = length();
        pos += n;
      case 5:
        pos += 4;
    }
  }
}
