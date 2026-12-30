import 'dart:async';

import 'package:flutter/gestures.dart';

/// Fingers for a tour that plays by itself. Places are parts of the screen,
/// from 0 to 1.
class Fingers {
  Fingers(this._view);

  final FlutterView _view;
  static int _next = 1000;
  static final Stopwatch _clock = Stopwatch()..start();

  Offset _at(Offset part) {
    final size = _view.physicalSize / _view.devicePixelRatio;
    return Offset(part.dx * size.width, part.dy * size.height);
  }

  /// Moves a finger along each of [paths] at once and lifts them while they
  /// still move, or after [hold].
  Future<void> move(
    List<(Offset from, Offset to)> paths, {
    int millis = 150,
    Duration hold = Duration.zero,
  }) async {
    final first = _next;
    _next += paths.length;
    final began = _clock.elapsed;
    final last = [for (final (from, _) in paths) _at(from)];
    void send(PointerEvent event) =>
        GestureBinding.instance.handlePointerEvent(event);
    for (var i = 0; i < paths.length; i++) {
      send(
        PointerDownEvent(
          viewId: _view.viewId,
          timeStamp: _clock.elapsed,
          pointer: first + i,
          position: last[i],
        ),
      );
    }
    for (var done = 0.0; done < 1;) {
      await Future<void>.delayed(const Duration(milliseconds: 8));
      final now = _clock.elapsed;
      done = ((now - began).inMicroseconds / (millis * 1000)).clamp(0, 1);
      for (final (i, (from, to)) in paths.indexed) {
        final at = _at(Offset.lerp(from, to, done)!);
        send(
          PointerMoveEvent(
            viewId: _view.viewId,
            timeStamp: now,
            pointer: first + i,
            position: at,
            delta: at - last[i],
          ),
        );
        last[i] = at;
      }
    }
    if (hold > Duration.zero) await Future<void>.delayed(hold);
    for (var i = 0; i < paths.length; i++) {
      send(
        PointerUpEvent(
          viewId: _view.viewId,
          timeStamp: _clock.elapsed,
          pointer: first + i,
          position: last[i],
        ),
      );
    }
  }

  Future<void> drag(Offset from, Offset to, {int millis = 150}) =>
      move([(from, to)], millis: millis);

  /// Two fingers side by side, both from [from] to [to] of the height.
  Future<void> tilt(double from, double to, {int millis = 150}) => move([
    for (final x in const [0.35, 0.65]) (Offset(x, from), Offset(x, to)),
  ], millis: millis);

  /// Two fingers about the middle, [from] to [to] of the width apart.
  Future<void> pinch(double from, double to, {int millis = 150}) => move([
    for (final side in const [-0.5, 0.5])
      (Offset(0.5 + side * from, 0.5), Offset(0.5 + side * to, 0.5)),
  ], millis: millis);

  Future<void> tap(Offset at) =>
      move([(at, at)], millis: 60, hold: const Duration(milliseconds: 30));

  Future<void> rest(double seconds) =>
      Future<void>.delayed(Duration(milliseconds: (seconds * 1000).round()));
}
