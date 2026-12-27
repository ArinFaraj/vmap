import 'dart:math' as math;

/// The frames of one stretch, by what each took on Flutter's two threads.
class Frames {
  final List<int> _ui = [], _raster = [];
  int _late = 0;

  int get length => _ui.length;

  /// Adds a frame that took [ui] and [raster] microseconds where the screen
  /// shows one each [interval].
  void add(int ui, int raster, double interval) {
    _ui.add(ui);
    _raster.add(raster);
    if (math.max(ui, raster) > interval) _late++;
  }

  /// Median, 99th percentile and slowest of each thread in milliseconds.
  @override
  String toString() => length == 0
      ? 'no frames'
      : 'ui ${_spread(_ui)}, raster ${_spread(_raster)}, '
            '${(100 * _late / length).toStringAsFixed(1)}% of $length late';

  static String _spread(List<int> micros) {
    final sorted = [...micros]..sort();
    String at(double part) {
      final i = (sorted.length * part).ceil() - 1;
      return (sorted[math.max(0, i)] / 1000).toStringAsFixed(1);
    }

    return '${at(0.5)}/${at(0.99)}/${at(1)}';
  }
}
