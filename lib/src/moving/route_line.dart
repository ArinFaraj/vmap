import 'dart:math' as math;
import 'dart:typed_data';

import 'package:latlong2/latlong.dart' show LatLng;

import '../camera/mercator.dart';
import 'places.dart';

/// Part of a route in a colour of its own, as slow traffic has: from [from]
/// to [to] metres along it, its [color] packed as red plus 256 green plus
/// 65536 blue.
typedef PaintedPart = ({double from, double to, int color});

/// A route's points in fractions of the world, unrolled where it crosses the
/// world's edge, and how far along it each is.
class RouteLine {
  factory RouteLine(List<LatLng> path, [List<PaintedPart> parts = const []]) {
    final x = <double>[], y = <double>[], along = <double>[];
    final color = <double>[];
    var metres = 0.0;
    for (final (i, place) in path.indexed) {
      final py = worldY(place.latitude);
      var px = worldX(place.longitude);
      if (i == 0) {
        x.add(px);
        y.add(py);
        along.add(0);
        continue;
      }
      px = Places.nearest(px, x.last);
      final fromX = x.last, fromY = y.last, from = metres;
      if (px == fromX && py == fromY) continue;
      metres += metresBetween(path[i - 1], place);
      final steps = math.max(
        1,
        (math.max((px - fromX).abs(), (py - fromY).abs()) * _pieces).ceil(),
      );
      for (var s = 1; s < steps; s++) {
        final t = s / steps;
        x.add(fromX + (px - fromX) * t);
        y.add(fromY + (py - fromY) * t);
        along.add(from + (metres - from) * t);
      }
      x.add(px);
      y.add(py);
      along.add(metres);
    }
    if (parts.isEmpty || x.length < 2) {
      return RouteLine._(_list(x), _list(y), _list(along), null);
    }
    // A point at each end of every part, so that no segment has two colours.
    final cuts = {
      for (final p in parts) ...[p.from, p.to],
    }.where((at) => at > 0 && at < metres).toList()..sort();
    final cx = <double>[], cy = <double>[], cut = <double>[];
    var next = 0;
    for (var i = 0; i < x.length; i++) {
      while (next < cuts.length && cuts[next] <= along[i]) {
        final at = cuts[next++];
        if (at == along[i]) continue;
        final t = (at - along[i - 1]) / (along[i] - along[i - 1]);
        cx.add(x[i - 1] + (x[i] - x[i - 1]) * t);
        cy.add(y[i - 1] + (y[i] - y[i - 1]) * t);
        cut.add(at);
      }
      cx.add(x[i]);
      cy.add(y[i]);
      cut.add(along[i]);
    }
    for (var i = 0; i + 1 < cut.length; i++) {
      final middle = (cut[i] + cut[i + 1]) / 2;
      final part = parts.lastWhere(
        (p) => p.from <= middle && middle < p.to,
        orElse: () => (from: 0, to: 0, color: -1),
      );
      color.add(part.color.toDouble());
    }
    color.add(color.last);
    return RouteLine._(_list(cx), _list(cy), _list(cut), _list(color));
  }

  RouteLine._(this.x, this.y, this.along, this.color);

  static Float64List _list(List<double> values) => Float64List.fromList(values);

  /// How many pieces a straight way round the world is cut into, so that the
  /// globe bends it.
  static const _pieces = 256;

  final Float64List x, y, along;

  /// The packed colour of the segment after each point, -1 for the route's
  /// own, or null when all are.
  final Float64List? color;

  int get points => x.length;

  /// Its length in metres.
  double get length => along.isEmpty ? 0 : along.last;

  /// The segment [metres] along, by its first point.
  int _segmentAt(double metres) {
    var low = 0, high = points - 2;
    while (low < high) {
      final middle = (low + high + 1) >> 1;
      if (along[middle] <= metres) {
        low = middle;
      } else {
        high = middle - 1;
      }
    }
    return low;
  }

  /// The place [metres] along, in fractions of the world.
  (double, double) worldAt(double metres) {
    if (points < 2) return (x[0], y[0]);
    final i = _segmentAt(metres);
    final span = along[i + 1] - along[i];
    final t = span <= 0 ? 0.0 : ((metres - along[i]) / span).clamp(0.0, 1.0);
    return (x[i] + (x[i + 1] - x[i]) * t, y[i] + (y[i + 1] - y[i]) * t);
  }

  /// Which way the route runs [metres] along, in degrees from north.
  double headingAt(double metres) {
    if (points < 2) return 0;
    final i = _segmentAt(metres);
    return headingOf(x[i + 1] - x[i], y[i + 1] - y[i]);
  }

  /// How far along the point of the route nearest [px], [py] is, looking from
  /// [from] to [to] metres alone.
  double nearest(double px, double py, double from, double to) {
    if (points < 2) return 0;
    var best = double.infinity, at = 0.0;
    px = Places.nearest(px, x[0]);
    // A route across the world's edge runs on into the next world.
    for (final shift
        in x.any((v) => (v - x[0]).abs() > 0.5)
            ? const [-1.0, 0.0, 1.0]
            : const [0.0]) {
      final qx = px + shift;
      final last = _segmentAt(to);
      for (var i = _segmentAt(from); i <= last; i++) {
        final dx = x[i + 1] - x[i], dy = y[i + 1] - y[i];
        final span = along[i + 1] - along[i];
        if (span <= 0) continue;
        final low = ((from - along[i]) / span).clamp(0.0, 1.0);
        final high = ((to - along[i]) / span).clamp(low, 1.0);
        final t = (((qx - x[i]) * dx + (py - y[i]) * dy) / (dx * dx + dy * dy))
            .clamp(low, high);
        final ox = x[i] + dx * t - qx, oy = y[i] + dy * t - py;
        final off = ox * ox + oy * oy;
        if (off >= best) continue;
        best = off;
        at = along[i] + span * t;
      }
    }
    return at;
  }

  /// The points left when none left out is more than [off], in fractions of
  /// the world, from the line through the rest.
  Int32List simplified(double off) {
    if (points < 3) {
      return Int32List.fromList([for (var i = 0; i < points; i++) i]);
    }
    final kept = Int32List(points);
    var count = 1, from = 0, far = 0.0;
    // The directions from the last point kept that pass every point since
    // within [off], as a middle and how far to either side of it.
    var low = 0.0, high = 0.0, middle = 0.0;
    var open = true;
    void keep(int i) {
      kept[count++] = i;
      from = i;
      far = 0;
      open = true;
    }

    for (var i = 1; i < points; i++) {
      final painted = color != null && color![i - 1] != color![from];
      if (painted && i - 1 > from) keep(i - 1);
      var dx = x[i] - x[from], dy = y[i] - y[from];
      var away = math.sqrt(dx * dx + dy * dy);
      if (away <= off && far <= off) continue;
      if (!open) {
        final turned = _turn(math.atan2(dy, dx) - middle);
        if (turned < low || turned > high || away < far - off) {
          keep(i - 1);
          dx = x[i] - x[from];
          dy = y[i] - y[from];
          away = math.sqrt(dx * dx + dy * dy);
          if (away <= off) continue;
        }
      }
      final direction = math.atan2(dy, dx);
      final room = away <= off ? math.pi : math.asin(off / away);
      if (open) {
        middle = direction;
        low = -room;
        high = room;
        open = false;
      } else {
        final turned = _turn(direction - middle);
        low = math.max(low, turned - room);
        high = math.min(high, turned + room);
      }
      far = math.max(far, away);
    }
    if (from != points - 1) kept[count++] = points - 1;
    return Int32List.sublistView(kept, 0, count);
  }

  static double _turn(double angle) => angle > math.pi
      ? angle - 2 * math.pi
      : angle < -math.pi
      ? angle + 2 * math.pi
      : angle;
}

/// A route's points as the GPU draws them at one zoom, a record each, and
/// where every run of [chunk] segments lies, to leave out those off the
/// screen.
class RouteRecords {
  factory RouteRecords(RouteLine line, [Int32List? kept]) {
    final count = kept?.length ?? line.points;
    int at(int i) => kept == null ? i : kept[i];
    final segments = math.max(0, count - 1);
    final data = Float32List((count + 2) * floats);
    void write(int record, int point) {
      final o = record * floats;
      Places.write(data, o, line.x[point], line.y[point]);
      data[o + 3] = line.along[point];
      data[o + 4] = line.color?[point] ?? -1;
    }

    if (segments > 0) {
      write(0, at(0));
      for (var i = 0; i < count; i++) {
        write(i + 1, at(i));
      }
      write(count + 1, at(count - 1));
    }
    final chunks = Float64List((segments + chunk - 1) ~/ chunk * 6);
    for (var c = 0; c * chunk < segments; c++) {
      final end = math.min((c + 1) * chunk, segments);
      var left = double.infinity, top = double.infinity;
      var right = -double.infinity, bottom = -double.infinity;
      for (var i = c * chunk; i <= end; i++) {
        final p = at(i);
        left = math.min(left, line.x[p]);
        right = math.max(right, line.x[p]);
        top = math.min(top, line.y[p]);
        bottom = math.max(bottom, line.y[p]);
      }
      chunks.setAll(c * 6, [
        left,
        top,
        right,
        bottom,
        line.along[at(c * chunk)],
        line.along[at(end)],
      ]);
    }
    return RouteRecords._(data, segments, chunks);
  }

  RouteRecords._(this.data, this.segments, this.chunks);

  /// The floats of a point: its packed place, how far along it is and the
  /// colour of the segment after it.
  static const floats = 5, bytes = floats * 4;

  /// The segments left out or drawn together.
  static const chunk = 128;

  /// The first point, every point, and the last one again, so that a segment
  /// finds a point before it and one after.
  Float32List data;
  final int segments;

  /// [data], which is let go of here.
  Float32List takeData() {
    final taken = data;
    data = Float32List(0);
    return taken;
  }

  /// The least and the most x of the route.
  late final double left = _most(0, math.min), right = _most(2, math.max);

  double _most(int at, double Function(double, double) pick) {
    var most = chunks[at];
    for (var o = at; o < chunks.length; o += 6) {
      most = pick(most, chunks[o]);
    }
    return most;
  }

  /// How far along the run that begins at segment [at] does, or the one that
  /// ends there.
  double alongAt(int at, {required bool end}) => end
      ? chunks[(at + chunk - 1) ~/ chunk * 6 - 1]
      : chunks[at ~/ chunk * 6 + 4];

  /// Each run's left, top, right and bottom in fractions of the world, and the
  /// metres along of its ends.
  final Float64List chunks;

  /// The runs of segments, first and end, with a part within [left], [top],
  /// [right], [bottom].
  List<(int, int)> within(
    double left,
    double top,
    double right,
    double bottom,
  ) {
    final runs = <(int, int)>[];
    for (var c = 0; c * 6 < chunks.length; c++) {
      final o = c * 6;
      if (chunks[o] > right ||
          chunks[o + 1] > bottom ||
          chunks[o + 2] < left ||
          chunks[o + 3] < top) {
        continue;
      }
      final first = c * chunk;
      final end = math.min(first + chunk, segments);
      if (runs.isNotEmpty && runs.last.$2 == first) {
        runs.last = (runs.last.$1, end);
      } else {
        runs.add((first, end));
      }
    }
    return runs;
  }
}
