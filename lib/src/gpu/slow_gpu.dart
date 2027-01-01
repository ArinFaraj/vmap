import 'dart:ui' show FramePhase, FrameTiming;

/// Finds a GPU too slow for what it draws.
///
/// Two things tell. The frames before may not be finished when the next is
/// due, and the last picture is shown again. Or Flutter waits for the GPU as it
/// rasters a frame, and no picture is ever shown again: frames then take most
/// of their turn on the display to raster, and come late.
class SlowGpu {
  /// What the maps of an app share, so that one opened later does not have to
  /// stutter until it is found again.
  static final SlowGpu shared = SlowGpu();

  /// How many frames in a row are weighed together, and how many of them
  /// may be late.
  static const window = 90, most = 30;

  int _frames = 0, _late = 0, _windows = 0;

  /// Set once two windows running were slow, so one stutter while a city loads
  /// does not count, and never taken back.
  bool found = false;

  /// Counts the GPU as too slow, for one that refused what it was given.
  void find() => found = true;

  /// Counts a frame, [late] when those before it were not finished.
  void count({required bool late}) {
    if (found) return;
    _frames++;
    if (late) _late++;
    if (_frames < window) return;
    _windows = _late > most ? _windows + 1 : 0;
    found = _windows >= 2;
    _frames = _late = 0;
  }

  /// How long the frames weighed together take, in microseconds. A number of
  /// them would pass twice as fast on a display of 120 Hz.
  static const stretch = 1500000;

  int _timed = 0, _rastered = 0, _passed = 0, _slowWindows = 0;
  int _lastNumber = -1;
  int? _finished;

  /// Weighs [frame], which a map was drawn in, on a display that shows [rate]
  /// of them a second.
  void time(FrameTiming frame, double rate) {
    // Each map of an app hands on the frames it was drawn in, and two of them
    // may be drawn in the same.
    if (rate <= 0 || frame.frameNumber <= _lastNumber) return;
    _lastNumber = frame.frameNumber;
    weigh(
      raster: frame.rasterDuration.inMicroseconds,
      finished: frame.timestampInMicroseconds(FramePhase.rasterFinish),
      turn: 1e6 / rate,
    );
  }

  /// Weighs a frame that took [raster] to raster and was [finished] then,
  /// where the display shows each for [turn], all in microseconds.
  void weigh({
    required int raster,
    required int finished,
    required double turn,
  }) {
    if (found) return;
    final before = _finished;
    _finished = finished;
    // After a longer gap the map had stood still.
    if (before == null || finished - before > 6 * turn) return;
    _timed++;
    _passed += finished - before;
    _rastered += raster;
    if (_passed < stretch) return;
    // Late frames alone are no sign: an app may be late with frames the GPU is
    // soon done with, and a display may show fewer than it says, to save power.
    final slow = _passed > 1.05 * _timed * turn && _rastered > 0.6 * _passed;
    _slowWindows = slow ? _slowWindows + 1 : 0;
    found = _slowWindows >= 2;
    _timed = _rastered = _passed = 0;
  }
}
