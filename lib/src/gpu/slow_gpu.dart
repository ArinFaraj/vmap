/// Finds a GPU too slow for what it draws, from how often it had not
/// finished the frames before when the next was due.
class SlowGpu {
  /// How many frames in a row are weighed together, and how many of them
  /// may be late.
  static const window = 90, most = 30;

  int _frames = 0, _late = 0, _windows = 0;

  /// Set once two windows running had more than [most] late frames, so one
  /// stutter while a city loads does not count, and never taken back.
  bool found = false;

  /// Counts the GPU as too slow, for one that refused what it was given.
  void find() => found = true;

  void count({required bool late}) {
    if (found) return;
    _frames++;
    if (late) _late++;
    if (_frames < window) return;
    _windows = _late > most ? _windows + 1 : 0;
    found = _windows >= 2;
    _frames = _late = 0;
  }
}
