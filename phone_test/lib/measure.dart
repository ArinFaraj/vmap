import 'dart:math' as math;

import 'package:vmap/debug.dart';

/// The frames of one stretch, by what each took on Flutter's two threads.
class Frames {
  final List<int> _ui = [], _raster = [];
  int _late = 0, _lateUi = 0, _lateRaster = 0;

  int get length => _ui.length;

  /// Adds a frame that took [ui] and [raster] microseconds where the screen
  /// shows one each [interval].
  void add(int ui, int raster, double interval) {
    _ui.add(ui);
    _raster.add(raster);
    if (math.max(ui, raster) <= interval) return;
    _late++;
    if (raster <= interval) _lateUi++;
    if (ui <= interval) _lateRaster++;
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

/// What the map itself spent on the UI thread, and its slowest paints.
/// Late frames with a long ui time and no slow paint waited for something
/// else: garbage collection or the app's own widgets.
String paintsOf(VmapTimings t, {int shadows = 0, int most = 10}) {
  if (t.frames == 0) return 'the map painted nothing';
  String ms(num micros) => (micros / 1000).toStringAsFixed(1);
  int took(String line) =>
      int.parse(RegExp(r'paint=(\d+)').firstMatch(line)?.group(1) ?? '0');
  final slow = [...t.slowPaints]..sort((a, b) => took(b).compareTo(took(a)));
  final nothing = RegExp(r' \w+=0(/0)?(?= |$)');
  return [
    '${t.frames} paints, mean ${ms(t.paintMicros / t.frames)} '
        '(labels ${ms(t.labelMicros / t.frames)}, '
        'of it placing ${ms(t.placeMicros / t.frames)}), '
        'most ${ms(t.maxPaintMicros)} (labels ${ms(t.maxLabelMicros)}, '
        'tiles ${ms(t.maxPrepMicros)}), ${t.paintsOver8ms} over 8 ms, '
        'shadows drawn $shadows times',
    for (final line in slow.take(most)) line.trim().replaceAll(nothing, ''),
  ].join('\n      ');
}
