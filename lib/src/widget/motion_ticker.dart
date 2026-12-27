import 'package:flutter/scheduler.dart';

import '../render/page_frames.dart';

/// Ticks a camera's animation in the frames its map moves in, which may
/// change on the way.
class MotionTicker {
  MotionTicker(TickerProvider provider, this._onTick) {
    _flutters = provider.createTicker((elapsed) => _tell(_before + elapsed));
  }

  final void Function(Duration elapsed) _onTick;
  late final Ticker _flutters;

  MapFrames? _frames;
  bool _runs = false;
  int _run = 0;

  /// How long the animation has run, whether it was told so yet, and how
  /// much of it was before Flutter or the page last took it over.
  Duration _elapsed = Duration.zero, _before = Duration.zero;
  bool _ticked = false;

  /// Whether the page ticks it now, and since when.
  bool _paged = false;
  Duration? _since;

  /// Starts an animation in [frames], or in Flutter's where that is null.
  void start(MapFrames? frames) {
    _frames = frames;
    _runs = true;
    _run++;
    _elapsed = Duration.zero;
    _ticked = _paged = false;
    _next();
  }

  void stop() {
    _runs = false;
    _flutters.stop();
  }

  void dispose() {
    _runs = false;
    _flutters.dispose();
  }

  void _next() {
    final frames = _frames;
    if (frames != null && frames.onPage) {
      if (!_paged) {
        _paged = true;
        _flutters.stop();
        _before = _elapsed;
        _since = _ticked ? frames.now : null;
      }
      final run = _run;
      frames.next(() {
        if (_runs && run == _run) _pageTick(frames.now);
      });
    } else if (_paged || !_flutters.isActive) {
      _paged = false;
      _before = _elapsed;
      _flutters.start();
    }
  }

  void _pageTick(Duration now) => _tell(_before + (now - (_since ??= now)));

  void _tell(Duration elapsed) {
    _elapsed = elapsed;
    _ticked = true;
    final run = _run;
    _onTick(elapsed);
    if (_runs && run == _run) _next();
  }
}
