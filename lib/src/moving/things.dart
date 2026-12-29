import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'places.dart';

/// Moving things as the GPU reads them, a record each: the place left, the
/// place gone to, when it left and how long it takes. The shader works out
/// where between them a thing is, so a record is written when a thing is told
/// to move and not again until it is told once more.
class Things {
  /// A record: the place left and the headings at either end; the place gone
  /// to, and the picture with the opacity; then the second it left, one over
  /// the seconds it takes, its size and its colour.
  static const floats = 12, bytes = floats * 4;

  static const _wayFloats = 6;
  static const _opacity = 4095, _pictures = 64, _turn = 4096;

  int count = 0;
  Float32List records = Float32List(16 * floats);

  /// Of each: the place left and the place gone to, in fractions of the world,
  /// when it left and how many seconds it takes.
  Float64List _ways = Float64List(16 * _wayFloats);

  /// The records changed since whoever sends them to the GPU cleared this, or
  /// all of them with [allChanged].
  final Set<int> changed = {};
  bool allChanged = false;

  /// The seconds [records] count from, and when the last thing arrives.
  double _epoch = 0, _until = 0;
  double _now = 0;

  /// The things told to move since the last frame, which leave with the next.
  final Set<int> _leaving = {};

  /// Whether a thing went across the world's edge.
  bool crossed = false;

  bool get moving => _leaving.isNotEmpty || _now < _until;

  double get seconds => _now - _epoch;

  int add(double x, double y) {
    if ((count + 1) * floats > records.length) {
      records = Float32List(records.length * 2)..setAll(0, records);
      _ways = Float64List(_ways.length * 2)..setAll(0, _ways);
    }
    final i = count++;
    final o = i * floats, w = i * _wayFloats;
    records.fillRange(o, o + floats, 0);
    _ways
      ..[w] = x
      ..[w + 1] = y
      ..[w + 2] = x
      ..[w + 3] = y
      ..[w + 4] = 0
      ..[w + 5] = 0;
    records
      ..[o + 7] = (_opacity * _pictures).toDouble()
      ..[o + 10] = 1
      ..[o + 11] = 0xFFFFFF.toDouble();
    Places.write(records, o, x, y);
    Places.write(records, o + 4, x, y);
    changed.add(i);
    return i;
  }

  /// Takes thing [i] out and puts the last one in its place, whose number it
  /// gives, or [i] when it was the last itself.
  int remove(int i) {
    final last = --count;
    _leaving.remove(i);
    if (i == last) return i;
    records.setRange(i * floats, (i + 1) * floats, records, last * floats);
    _ways.setRange(
      i * _wayFloats,
      (i + 1) * _wayFloats,
      _ways,
      last * _wayFloats,
    );
    if (_leaving.remove(last)) _leaving.add(i);
    changed.add(i);
    return last;
  }

  void clear() {
    count = 0;
    _until = 0;
    changed.clear();
    _leaving.clear();
    crossed = false;
  }

  /// How far along its way thing [i] is as it was last drawn, from 0 to 1.
  double _along(int i) {
    final w = i * _wayFloats;
    final takes = _ways[w + 5];
    if (takes <= 0) return 1;
    if (_leaving.contains(i)) return 0;
    return ((_now - _ways[w + 4]) / takes).clamp(0.0, 1.0);
  }

  /// Whether a thing still on its way passes over [ground], in fractions of
  /// the world with x running on past its edges, or anywhere with null.
  bool goesOver(ui.Rect? ground) {
    for (var i = 0; i < count; i++) {
      final w = i * _wayFloats;
      if (_ways[w + 4] + _ways[w + 5] <= _now) continue;
      if (ground == null) return true;
      final top = math.min(_ways[w + 1], _ways[w + 3]);
      if (top > ground.bottom) continue;
      if (math.max(_ways[w + 1], _ways[w + 3]) < ground.top) continue;
      final left = math.min(_ways[w], _ways[w + 2]);
      final right = math.max(_ways[w], _ways[w + 2]);
      if ((ground.left - right).ceil() <= (ground.right - left).floor()) {
        return true;
      }
    }
    return false;
  }

  /// Where thing [i] was last drawn, in fractions of the world.
  double xOf(int i) => _between(i, 0);
  double yOf(int i) => _between(i, 1);

  double _between(int i, int axis) {
    final from = _ways[i * _wayFloats + axis];
    final to = _ways[i * _wayFloats + axis + 2];
    return from == to ? to : from + (to - from) * _along(i);
  }

  /// Its heading as it was last drawn, in degrees.
  double headingOf(int i) {
    final word = records[i * floats + 3].toInt();
    final from = word % _turn, to = word ~/ _turn;
    return (from + _turned(from, to) * _along(i)) * 360 / _turn % 360;
  }

  static int _turned(int from, int to) =>
      (to - from + _turn ~/ 2) % _turn - _turn ~/ 2;

  int pictureOf(int i) => records[i * floats + 7].toInt() % _pictures;
  double sizeOf(int i) => records[i * floats + 10];
  double opacityOf(int i) =>
      (records[i * floats + 7].toInt() ~/ _pictures) / _opacity;

  /// Sends thing [i] from where it is to [x], [y] and round to [heading],
  /// evenly in [takes] seconds. Without a place or a heading it keeps the one
  /// it was going to.
  void send(int i, double? x, double? y, double? heading, double takes) {
    final o = i * floats, w = i * _wayFloats;
    var fromX = xOf(i);
    final fromY = yOf(i), facing = headingOf(i);
    final world = fromX.floorToDouble();
    fromX -= world;
    final toX = Places.nearest(x ?? _ways[w + 2], fromX);
    final toY = y ?? _ways[w + 3];
    if (toX < 0 || toX >= 1) crossed = true;
    final still = takes <= 0;
    _ways
      ..[w] = still ? toX : fromX
      ..[w + 1] = still ? toY : fromY
      ..[w + 2] = toX
      ..[w + 3] = toY
      ..[w + 5] = takes;
    final to = heading == null
        ? records[o + 3].toInt() ~/ _turn
        : (heading / 360 * _turn).round() % _turn;
    final from = still ? to : (facing / 360 * _turn).round() % _turn;
    Places.write(records, o, _ways[w], _ways[w + 1]);
    Places.write(records, o + 4, toX, toY);
    records
      ..[o + 3] = (from + to * _turn).toDouble()
      ..[o + 9] = still ? 0 : 1 / takes;
    if (still) {
      _leaving.remove(i);
    } else {
      _leaving.add(i);
    }
    changed.add(i);
  }

  void paint(int i, {int? picture, double? opacity, double? size, int? color}) {
    final o = i * floats;
    if (picture != null || opacity != null) {
      final word = records[o + 7].toInt();
      final shown = opacity == null
          ? word ~/ _pictures
          : (opacity.clamp(0.0, 1.0) * _opacity).round();
      records[o + 7] = ((picture ?? word % _pictures) + shown * _pictures)
          .toDouble();
    }
    if (size != null) records[o + 10] = size;
    if (color != null) records[o + 11] = color.toDouble();
    changed.add(i);
  }

  /// The seconds a record's times may reach before they are counted anew: as
  /// floats they are then exact to a tenth of a millisecond.
  static const _era = 1024.0;

  /// Moves the clock to [now]: what was told to move since leaves here.
  void settle(double now) {
    _now = now;
    if (now - _epoch > _era) {
      _epoch = now;
      for (var i = 0; i < count; i++) {
        records[i * floats + 8] = _ways[i * _wayFloats + 4] - _epoch;
      }
      allChanged = true;
    }
    for (final i in _leaving) {
      final w = i * _wayFloats;
      _ways[w + 4] = now;
      records[i * floats + 8] = now - _epoch;
      _until = math.max(_until, now + _ways[w + 5]);
    }
    _leaving.clear();
  }
}
