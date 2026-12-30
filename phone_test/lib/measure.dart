import 'dart:math' as math;

import 'package:vmap/debug.dart';

/// The frames of one stretch, by what each took on Flutter's two threads.
class Frames {
  final List<int> _ui = [], _raster = [];
  final List<(int, int, int)> _long = [];
  int _late = 0, _lateUi = 0, _lateRaster = 0;

  int get length => _ui.length;

  /// Adds a frame that took [ui] and [raster] microseconds where the screen
  /// shows one each [interval], [at] microseconds after the step began.
  void add(int ui, int raster, double interval, {int at = 0}) {
    _ui.add(ui);
    _raster.add(raster);
    if (math.max(ui, raster) > SlowPaints.long) _long.add((at, ui, raster));
    if (math.max(ui, raster) <= interval) return;
    _late++;
    if (raster <= interval) _lateUi++;
    if (ui <= interval) _lateRaster++;
  }

  /// Every frame as long as a freeze, or null without any.
  String? get overLong {
    if (_long.isEmpty) return null;
    String ms(int micros) => (micros / 1000).toStringAsFixed(0);
    return '${_long.length} frames over ${SlowPaints.long ~/ 1000} ms: ${[for (final (at, ui, raster) in _long.take(100)) '${(at / 1e6).toStringAsFixed(1)} s in ui ${ms(ui)} raster ${ms(raster)}', if (_long.length > 100) 'and ${_long.length - 100} more'].join(', ')}';
  }

  /// Median, 99th percentile and slowest of each thread in milliseconds, and
  /// which thread the late frames waited for.
  @override
  String toString() => length == 0
      ? 'no frames'
      : 'ui ${_spread(_ui)}, raster ${_spread(_raster)}, '
            '${(100 * _late / length).toStringAsFixed(1)}% of $length late$_waited';

  String get _waited => _late == 0
      ? ''
      : ' ($_lateUi by ui, $_lateRaster by raster, '
            '${_late - _lateUi - _lateRaster} by both)';

  static String _spread(List<int> micros) {
    final sorted = [...micros]..sort();
    String at(double part) {
      final i = (sorted.length * part).ceil() - 1;
      return (sorted[math.max(0, i)] / 1000).toStringAsFixed(1);
    }

    return '${at(0.5)}/${at(0.99)}/${at(1)}';
  }
}

/// The map's slow paints since it was made: each one over [long], and the
/// slowest of the others. vmap itself keeps only the last few hundred.
class SlowPaints {
  static const long = 50000;
  static const _most = 200, _others = 10;
  static final _nothing = RegExp(r' (?!cpu)\w+=0(/0)?(?= |$)');

  final List<(int, String)> _long = [], _short = [];
  int _untold = 0;

  /// Takes over what [t] noted, [micros] after the step began.
  void take(VmapTimings t, int micros) {
    if (t.slowPaints.isEmpty) return;
    final at = '${(micros / 1e6).toStringAsFixed(1)} s in: ';
    for (final line in t.slowPaints) {
      final took = int.parse(
        RegExp(r'paint=(\d+)').firstMatch(line)?.group(1) ?? '0',
      );
      final said = (took, '$at${line.trim().replaceAll(_nothing, '')}');
      if (took <= long) {
        _short.add(said);
      } else if (_long.length < _most) {
        _long.add(said);
      } else {
        _untold++;
      }
    }
    t.slowPaints.clear();
    if (_short.length > _others) {
      _short.sort((a, b) => b.$1.compareTo(a.$1));
      _short.length = _others;
    }
  }

  /// Every paint over [long] in the order they came, or null without any.
  String? get overLong => _long.isEmpty
      ? null
      : [
          '${_long.length + _untold} paints over ${long ~/ 1000} ms:',
          for (final (_, line) in _long) line,
          if (_untold > 0) 'and $_untold more',
        ].join('\n         ');

  /// The slowest that [overLong] leaves out, the slowest first.
  List<String> get others => [
    for (final (_, line) in [..._short]..sort((a, b) => b.$1.compareTo(a.$1)))
      line,
  ];
}

/// What the map itself spent on the UI thread, and its slowest paints.
/// Late frames with a long ui time and no slow paint waited for something
/// else: garbage collection or the app's own widgets.
String paintsOf(VmapTimings t, SlowPaints slow, {int shadows = 0}) {
  if (t.frames == 0) return 'the map painted nothing';
  String ms(num micros) => (micros / 1000).toStringAsFixed(1);
  return [
    '${t.frames} paints, mean ${ms(t.paintMicros / t.frames)} '
        '(labels ${ms(t.labelMicros / t.frames)}, '
        'of it placing ${ms(t.placeMicros / t.frames)}), '
        'most ${ms(t.maxPaintMicros)} (labels ${ms(t.maxLabelMicros)}, '
        'tiles ${ms(t.maxPrepMicros)}), ${t.paintsOver8ms} over 8 ms, '
        'shadows drawn $shadows times',
    ...slow.others,
  ].join('\n      ');
}
