import 'package:flutter/animation.dart';
import 'package:vmap/vmap.dart';

/// Moves the camera of a step until the step ends or a finger takes the map.
class Director {
  Director(this._controller, {this.onStyle, this.onRead, this.onRound});

  final VmapController _controller;
  final void Function(VmapStyle style)? onStyle;
  final Future<void> Function(String when)? onRead;

  /// Called each time the script has played to its end.
  final void Function()? onRound;
  bool stopped = false;

  Future<void> play(Future<void> Function(Director) script) async {
    try {
      while (!stopped) {
        await script(this);
        onRound?.call();
        await rest(0.1);
      }
    } on _Stopped {
      stopped = true;
    }
  }

  void stop() => stopped = true;

  Future<void> rest(double seconds) async {
    _check();
    await Future<void>.delayed(_time(seconds));
    _check();
  }

  /// Draws the map in [style] from now on.
  void show(VmapStyle style) {
    _check();
    onStyle?.call(style);
  }

  /// Reads the memory, the first time the script comes here.
  Future<void> read(String when) async {
    await onRead?.call(when);
    _check();
  }

  Future<void> fly(VmapCamera to, {double? seconds}) => _moved(
    _controller.flyTo(to, duration: seconds == null ? null : _time(seconds)),
  );

  Future<void> ease(
    VmapCamera to,
    double seconds, {
    Curve curve = Curves.easeInOut,
  }) => _moved(_controller.easeTo(to, duration: _time(seconds), curve: curve));

  /// Turns by [degrees], under half a circle at a time.
  Future<void> turn(double degrees, double seconds) => ease(
    _controller.camera.copyWith(bearing: _controller.camera.bearing + degrees),
    seconds,
    curve: Curves.linear,
  );

  Future<void> _moved(Future<bool> move) async {
    _check();
    if (!await move) stopped = true;
    _check();
  }

  void _check() {
    if (stopped) throw const _Stopped();
  }

  static Duration _time(double seconds) =>
      Duration(microseconds: (seconds * 1e6).round());
}

class _Stopped implements Exception {
  const _Stopped();
}
