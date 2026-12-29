import 'dart:typed_data';

/// [i] as a double. In compiled code `toDouble` makes an object of it, which
/// a sum does not.
@pragma('vm:prefer-inline')
double real(int i) => 0.0 + i;

/// The numbers of [data] from [from] to before [to] in half the bytes each.
/// `Float32List.fromList` makes an object of every one it takes from a view.
Float32List narrowed(Float64List data, int from, int to) {
  final out = Float32List(to - from);
  for (var i = 0; i < out.length; i++) {
    out[i] = data[from + i];
  }
  return out;
}

/// A growable list of doubles kept in one typed array. A `List<double>`
/// holds each element as its own heap object, and the tile and glyph
/// isolates share the UI isolate's heap, so their garbage is collected in
/// pauses the UI thread waits out.
class DoubleBuffer {
  DoubleBuffer([int capacity = 256]) : _data = _list(capacity);

  /// The lists given back, up to [_mostSpare] numbers of them, for the next
  /// buffers: the lists one tile is collected in take a megabyte and more.
  static final List<Float64List> _spares = [];
  static int _spare = 0;
  static const _mostSpare = 1 << 17, _leastSpare = 1024;

  static Float64List _list(int size) {
    if (size >= _leastSpare) {
      for (var i = _spares.length - 1; i >= 0; i--) {
        final list = _spares[i];
        if (list.length != size) continue;
        _spares[i] = _spares.last;
        _spares.length--;
        _spare -= size;
        return list;
      }
    }
    return Float64List(size);
  }

  static void _give(Float64List list) {
    final size = list.length;
    if (size < _leastSpare || _spare + size > _mostSpare) return;
    _spares.add(list);
    _spare += size;
  }

  /// Gives the list back for another buffer to write to, so nothing may still
  /// look at [data]. This buffer is empty then, and can be used again.
  void release() {
    _give(_data);
    _data = _none;
    length = 0;
  }

  static final _none = Float64List(0);

  Float64List _data;
  int length = 0;

  bool get isEmpty => length == 0;

  double operator [](int i) => _data[i];

  void add(double v) {
    if (length == _data.length) _grow(length + 1);
    _data[length++] = v;
  }

  void add2(double a, double b) {
    if (length + 2 > _data.length) _grow(length + 2);
    _data[length++] = a;
    _data[length++] = b;
  }

  void add4(double a, double b, double c, double d) {
    if (length + 4 > _data.length) _grow(length + 4);
    _data[length++] = a;
    _data[length++] = b;
    _data[length++] = c;
    _data[length++] = d;
  }

  void addBuffer(DoubleBuffer other) => addRange(other._data, 0, other.length);

  /// Adds [source] from [start] to before [end].
  void addRange(Float64List source, int start, int end) {
    final n = end - start;
    if (length + n > _data.length) _grow(length + n);
    // A short range costs less copied here than handed to the browser.
    if (n > 64) {
      _data.setRange(length, length + n, source, start);
    } else {
      final to = _data, at = length - start;
      for (var i = start; i < end; i++) {
        to[at + i] = source[i];
      }
    }
    length += n;
  }

  /// What is held, in the first [length] places of a list that adding more
  /// may replace.
  Float64List get data => _data;

  void clear() => length = 0;

  void _grow(int need) {
    final old = _data;
    var size = old.isEmpty ? 64 : old.length * (old.length < 4096 ? 4 : 2);
    while (size < need) {
      size *= 2;
    }
    _data = _list(size)..setRange(0, length, old);
    _give(old);
  }

  Float32List toFloat32List() => narrowed(_data, 0, length);

  Float64List toFloat64List() => _data.sublist(0, length);
}

/// A growable list of unsigned 32 bit indices kept in one typed array.
class IndexBuffer {
  IndexBuffer([int capacity = 256]) : _data = Uint32List(capacity);

  Uint32List _data;
  int length = 0;

  bool get isEmpty => length == 0;

  int operator [](int i) => _data[i];

  void add(int v) {
    if (length == _data.length) {
      _data = Uint32List(_data.length * 2)..setRange(0, length, _data);
    }
    _data[length++] = v;
  }

  void add3(int a, int b, int c) {
    add(a);
    add(b);
    add(c);
  }

  Uint32List toList() => _data.sublist(0, length);
}
