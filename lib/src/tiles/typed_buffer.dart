import 'dart:async';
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

/// Lists to work in, given back for the next tile. Dart looks through its whole
/// heap again for each megabyte of large lists made anew, and stops the map for
/// a few milliseconds at the end of it, whichever isolate made them.
class Spares<T extends TypedDataList<num>> {
  Spares._(this._make);

  static final doubles = Spares<Float64List>._(Float64List.new);
  static final floats = Spares<Float32List>._(Float32List.new);
  static final shorts = Spares<Uint16List>._(Uint16List.new);
  static final words = Spares<Uint32List>._(Uint32List.new);

  /// The most bytes this isolate keeps, the lists used last. One tile of a city
  /// takes several megabytes.
  static const mostBytes = 32 << 20;
  static const _leastBytes = 8192;

  /// How long lists that no tile asks for are kept.
  static const _rests = Duration(seconds: 2);

  /// Every kind's lists, those given back last at the end.
  static final List<TypedDataList<num>> _kept = [];

  /// The bytes kept.
  static int bytes = 0;
  static bool _used = false;
  static Timer? _resting;

  final T Function(int) _make;

  /// A list with room for [size] numbers or more, with anything in it.
  T take(int size) {
    var room = 1024;
    while (room < size) {
      room *= 2;
    }
    if (size < 1024) return _make(size);
    _used = true;
    for (var i = _kept.length - 1; i >= 0; i--) {
      final list = _kept[i];
      if (list is! T || list.length < size || list.length > room * 2) continue;
      _kept.removeAt(i);
      bytes -= list.lengthInBytes;
      return list;
    }
    return _make(room);
  }

  /// Keeps [list] for another to write to, so nothing may still look at it.
  void give(T list) {
    final size = list.lengthInBytes;
    if (size < _leastBytes || size > mostBytes) return;
    _kept.add(list);
    bytes += size;
    while (bytes > mostBytes) {
      bytes -= _kept.removeAt(0).lengthInBytes;
    }
    _resting ??= Zone.root.createPeriodicTimer(_rests, _rest);
  }

  static void _rest(Timer timer) {
    if (_used) {
      _used = false;
      return;
    }
    timer.cancel();
    _resting = null;
    _kept.clear();
    bytes = 0;
  }
}

/// A growable list of doubles kept in one typed array. A `List<double>`
/// holds each element as its own heap object, and the tile and glyph
/// isolates share the UI isolate's heap, so their garbage is collected in
/// pauses the UI thread waits out.
class DoubleBuffer {
  DoubleBuffer([int capacity = 256]) : _data = Spares.doubles.take(capacity);

  /// Gives the list back for another buffer to write to, so nothing may still
  /// look at [data]. This buffer is empty then, and can be used again.
  void release() {
    Spares.doubles.give(_data);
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
    _data = Spares.doubles.take(size)..setRange(0, length, old);
    Spares.doubles.give(old);
  }

  Float32List toFloat32List() => narrowed(_data, 0, length);

  Float64List toFloat64List() => _data.sublist(0, length);
}

/// A growable list of unsigned 32 bit indices kept in one typed array.
class IndexBuffer {
  IndexBuffer([int capacity = 256]) : _data = Spares.words.take(capacity);

  /// As [DoubleBuffer.release].
  void release() {
    Spares.words.give(_data);
    _data = _none;
    length = 0;
  }

  static final _none = Uint32List(0);

  Uint32List _data;
  int length = 0;

  bool get isEmpty => length == 0;

  int operator [](int i) => _data[i];

  void add(int v) {
    if (length == _data.length) {
      final old = _data;
      _data = Spares.words.take(old.isEmpty ? 64 : old.length * 2)
        ..setRange(0, length, old);
      Spares.words.give(old);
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
