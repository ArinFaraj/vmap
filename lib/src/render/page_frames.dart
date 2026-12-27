import 'dart:ui' show VoidCallback;

import 'package:flutter/scheduler.dart' show SchedulerBinding;

import 'page_frames_none.dart'
    if (dart.library.js_interop) 'page_frames_web.dart';

/// The browser's own frames, for a map whose frame needs nothing of
/// Flutter's canvases: a frame of Flutter's draws them all again. Null
/// outside a browser.
final PageFrames? pageFrames = switch (askForFrame) {
  null => null,
  final ask => PageFrames(ask),
};

/// Runs what each frame of a page begins with, and then what paints, so a
/// map told in the first of them is painted in the same frame.
class PageFrames {
  PageFrames(this._ask);

  /// Calls back in the page's next frame, with the time it began.
  final void Function(void Function(Duration now) run) _ask;

  /// When the last frame began, on the clock of Flutter's frames.
  Duration now = Duration.zero;

  List<VoidCallback> _first = [], _paints = [];
  bool _asked = false, _beginning = false;

  /// Calls [run] as the next frame begins.
  void begin(VoidCallback run) {
    _first.add(run);
    _want();
  }

  /// Calls [run] when the next frame paints: this one, while it begins.
  void paint(VoidCallback run) {
    _paints.add(run);
    if (!_beginning) _want();
  }

  void _want() {
    if (_asked) return;
    _asked = true;
    _ask(_frame);
  }

  void _frame(Duration now) {
    this.now = now;
    _asked = false;
    final first = _first;
    _first = [];
    _beginning = true;
    try {
      for (final run in first) {
        run();
      }
    } finally {
      _beginning = false;
      final paints = _paints;
      _paints = [];
      for (final run in paints) {
        run();
      }
    }
  }
}

/// The frames a map moves in: Flutter's, or the page's own while the map
/// needs nothing of Flutter's.
class MapFrames {
  bool onPage = false;

  /// Calls [run] as the next frame begins.
  void next(VoidCallback run) {
    if (onPage) {
      pageFrames!.begin(run);
    } else {
      SchedulerBinding.instance.scheduleFrameCallback((_) => run());
    }
  }

  /// When the last frame of either began.
  Duration get now {
    final flutters = SchedulerBinding.instance.currentSystemFrameTimeStamp;
    final pages = pageFrames?.now ?? Duration.zero;
    return pages > flutters ? pages : flutters;
  }
}
