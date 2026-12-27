import 'dart:math' as math;
import 'dart:typed_data';

import 'package:vector_math/vector_math_64.dart';

/// Every pose a model takes: a matrix for each bone, three rows of four, for
/// each step of each clip. Step 0 is the pose of the file itself, and bone 0
/// never moves.
class Motion {
  Motion(this.matrices, this.bones, this.clips);

  final Float32List matrices;
  final int bones;
  final List<Clip> clips;

  /// The numbers of a step.
  int get stride => bones * 12;
  int get steps => matrices.length ~/ stride;

  /// The clip called [name], or the first where that is null.
  Clip? clip(String? name) {
    if (name == null) return clips.firstOrNull;
    for (final clip in clips) {
      if (clip.name == name) return clip;
    }
    return null;
  }
}

/// One animation of a file: [steps] poses from [first], the last of them at
/// its end.
class Clip {
  Clip(this.name, this.first, this.steps, this.seconds);

  final String name;
  final int first, steps;
  final double seconds;
}

/// What moves one part of a node.
class Track {
  Track(this.node, this.path, this.times, this.values, this.how);

  final int node;

  /// `translation`, `rotation` or `scale`, and `STEP`, `LINEAR` or
  /// `CUBICSPLINE`.
  final String path, how;
  final Float64List times, values;

  int get _width => path == 'rotation' ? 4 : 3;

  /// Writes what it says at [time] into [out].
  void at(double time, Float64List out) {
    final width = _width;
    final cubic = how == 'CUBICSPLINE';
    final stride = cubic ? width * 3 : width, inset = cubic ? width : 0;
    var low = 0, high = times.length - 1;
    if (time <= times.first) {
      high = 0;
    } else if (time >= times.last) {
      low = high;
    }
    while (high - low > 1) {
      final middle = (low + high) >> 1;
      times[middle] <= time ? low = middle : high = middle;
    }
    final a = low * stride + inset, b = high * stride + inset;
    final gap = times[high] - times[low];
    final t = gap <= 0 || how == 'STEP' ? 0.0 : (time - times[low]) / gap;
    if (cubic) {
      final t2 = t * t, t3 = t2 * t;
      for (var k = 0; k < width; k++) {
        out[k] =
            (2 * t3 - 3 * t2 + 1) * values[a + k] +
            (t3 - 2 * t2 + t) * gap * values[a + width + k] +
            (3 * t2 - 2 * t3) * values[b + k] +
            (t3 - t2) * gap * values[b - width + k];
      }
    } else {
      var from = 1 - t, to = t;
      if (width == 4) {
        var dot = 0.0;
        for (var k = 0; k < 4; k++) {
          dot += values[a + k] * values[b + k];
        }
        final side = dot < 0 ? -1.0 : 1.0;
        dot = dot.abs();
        if (dot < 0.9995) {
          final angle = math.acos(dot), whole = math.sin(angle);
          from = math.sin(angle * (1 - t)) / whole;
          to = math.sin(angle * t) / whole;
        }
        to *= side;
      }
      for (var k = 0; k < width; k++) {
        out[k] = values[a + k] * from + values[b + k] * to;
      }
    }
    if (width != 4) return;
    var long = 0.0;
    for (var k = 0; k < 4; k++) {
      long += out[k] * out[k];
    }
    if (long <= 0) return;
    long = math.sqrt(long);
    for (var k = 0; k < 4; k++) {
      out[k] /= long;
    }
  }
}

/// Works out the poses of [clips], each a name with its tracks. [pose] gives
/// the bones as the nodes stand once [Track.at] has told them how at a time,
/// or as the file has them for null.
Motion bake(
  List<(String, List<Track>)> clips,
  List<Matrix4> Function(List<Track> tracks, double? time) pose, {
  int mostBytes = 16 << 20,
}) {
  final rest = pose(const [], null);
  final bones = rest.length, stride = bones * 12;
  Float32List poses(List<Matrix4> Function(int step) at, int steps) {
    final out = Float32List(steps * stride);
    for (var step = 0, o = 0; step < steps; step++) {
      for (final bone in at(step)) {
        final m = bone.storage;
        for (var row = 0; row < 3; row++) {
          for (var c = 0; c < 4; c++) {
            out[o++] = m[row + c * 4];
          }
        }
      }
    }
    return out;
  }

  var seconds = 0.0;
  for (final (_, tracks) in clips) {
    seconds += _lengthOf(tracks);
  }
  final most = mostBytes / (stride * 4) / math.max(seconds, 1e-3);
  final parts = [poses((_) => rest, 1)];
  final made = <Clip>[];
  var first = 1;
  for (final (name, tracks) in clips) {
    final long = _lengthOf(tracks);
    late Float32List part;
    late int steps;
    // More of them until a bone turns little enough from one to the next for
    // the shader to mix the two.
    for (var rate = 30.0; ; rate *= 2) {
      final held = math.min(rate, most);
      steps = 1 + (long * held - 1e-3).ceil();
      part = poses(
        (step) => pose(tracks, long * step / math.max(steps - 1, 1)),
        steps,
      );
      if (held < rate || rate >= 120 || _calm(part, stride)) break;
    }
    parts.add(part);
    made.add(Clip(name, first, steps, long));
    first += steps;
  }
  final all = Float32List(first * stride);
  var at = 0;
  for (final part in parts) {
    all.setAll(at, part);
    at += part.length;
  }
  return Motion(all, bones, made);
}

double _lengthOf(List<Track> tracks) =>
    tracks.fold(0, (long, track) => math.max(long, track.times.last));

/// Whether no bone turns more than about 20 degrees in a step.
bool _calm(Float32List poses, int stride) {
  for (var i = stride; i < poses.length; i += 12) {
    var same = 0.0, a = 0.0, b = 0.0;
    for (var k = 0; k < 12; k++) {
      if (k % 4 == 3) continue;
      final now = poses[i + k], before = poses[i + k - stride];
      same += now * before;
      a += now * now;
      b += before * before;
    }
    // The trace of the turn between them is 1 + 2 cos.
    if (a > 0 && b > 0 && same / math.sqrt(a * b) < 0.96) return false;
  }
  return true;
}
