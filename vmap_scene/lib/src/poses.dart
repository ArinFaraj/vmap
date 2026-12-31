import 'dart:typed_data';

import 'package:flutter/scheduler.dart';

import 'layer.dart';
import 'model.dart';
import 'motion.dart';
import 'standing.dart';

/// The pose of each model in view, as the shaders read it.
class Poses {
  Poses(this.motion, this._name);

  final Motion motion;
  final String _name;

  /// Where its pose begins among the texels, where the next does, how much of
  /// that is mixed in, and which picture its shadow has, below zero for none.
  static const floats = 4;

  Float32List _floats = Float32List(floats * 16);
  int _count = 0;

  Float32List get numbers =>
      Float32List.sublistView(_floats, 0, _count * floats);

  /// Smaller ones take the nearest pose there is: the shader then reads half
  /// as much.
  static const _mixPixels = 24.0;

  /// Has one model, in the pose of its file.
  void standStill() {
    _count = 1;
    _floats.setAll(0, const [0, 0, 0, -1]);
  }

  /// Works out the poses of [standing]'s models. True where one of them moves
  /// on by itself.
  bool take(List<VmapModelPlace> places, Standing standing) {
    _count = standing.count;
    if (_floats.length < _count * floats) {
      _floats = Float32List(_count * floats * 5 ~/ 4);
    }
    var moves = false;
    final texels = motion.bones * 3;
    double? now;
    String? name;
    var clip = motion.clip(null);
    for (var i = 0; i < _count; i++) {
      final (place: which, :pixels, key: _, slot: _) = standing.order[i];
      final played = places[which].animation;
      var a = 0, b = 0;
      var mixed = 0.0;
      if (played != null) {
        if (!identical(played.name, name)) {
          name = played.name;
          clip = motion.clip(name);
        }
        if (clip == null) {
          throw VmapModelException(
            _name,
            'it has no animation ${played.name}, only '
            '${motion.clips.map((clip) => clip.name).join(', ')}',
          );
        }
        var part = played.phase;
        if (played.speed != 0 && clip.seconds > 0) {
          part += (now ??= _seconds()) * played.speed / clip.seconds;
          moves = true;
        }
        if (part < 0 || part > 1) part -= part.floorToDouble();
        final step = part * (clip.steps - 1);
        a = step.floor();
        mixed = step - a;
        if (pixels < _mixPixels) {
          a = step.round();
          mixed = 0;
        }
        b = clip.first + (mixed > 0 ? a + 1 : a);
        a += clip.first;
      }
      final at = i * floats;
      _floats
        ..[at] = (a * texels).toDouble()
        ..[at + 1] = (b * texels).toDouble()
        ..[at + 2] = mixed
        ..[at + 3] = -1;
    }
    return moves;
  }

  static final Stopwatch _watch = Stopwatch()..start();
  static double? _ahead;

  /// The time of the frame being built, so that steps are as even as frames
  /// are, or a plain clock's where the map draws between frames.
  static double _seconds() {
    final plain = _watch.elapsedMicroseconds / 1e6;
    final binding = SchedulerBinding.instance;
    if (binding.schedulerPhase != SchedulerPhase.persistentCallbacks) {
      return plain;
    }
    final frame = binding.currentSystemFrameTimeStamp.inMicroseconds / 1e6;
    var ahead = _ahead;
    if (ahead == null || (frame + ahead - plain).abs() > 0.1) {
      ahead = _ahead = plain - frame;
    }
    return frame + ahead;
  }
}
