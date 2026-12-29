import 'dart:math' as math;
import 'dart:typed_data';

import 'collision_boxes.dart';
import 'label_path.dart';
import 'label_state.dart';
import 'label_view.dart';
import '../tiles/built_tile.dart';

/// Lays names along roads: straight where the road is straight enough, bent
/// along it where it is not, and not twice close together.
class RoadLabels {
  RoadLabels(this._view, this._boxes);

  final LabelView _view;
  final CollisionBoxes _boxes;

  /// Road names follow bends. Off, a name is only written where the road is
  /// straight enough to carry it.
  bool curved = true;

  final Map<String, List<LabelState>> _placed = {};

  /// Forgets the names placed in the last pass.
  void startPass() {
    _placed.removeWhere((_, same) => same.isEmpty);
    for (final same in _placed.values) {
      same.clear();
    }
  }

  /// Remembers [st] as placed, so the same name keeps away from it.
  void placed(LabelState st) => (_placed[st.candidate.text] ??= []).add(st);

  /// How close two of the same name may be, in logical pixels.
  static const double _repeatDistance = 260;

  /// The same for an upright name along a road, such as its number: it is
  /// short, and belongs to the one stretch it stands on.
  static const double signDistance = 160;

  /// Finds a straight enough stretch around the road's middle to carry text
  /// [textW] pixels long, and sets the label's anchor and angle to it.
  bool fit(
    LabelState st,
    TileLabel road,
    double textW,
    double textH,
    double unitPx, {
    double? maxBend,
    bool mapLibre = false,
    double shift = 0,
    double inset = 0,
  }) {
    final line = road.tile.line!;
    final half = textW / 2 / unitPx;
    // How far along the road its text-offset and anchor move the name.
    final moved = shift / unitPx;
    // As MapLibre's placeGlyphsAlongLine: centred on its anchor, moved along
    // the road by its offset, and gone when it runs off either end of the
    // line; its bends were held to the layer's max angle when the anchor
    // was chosen.
    // It measures from the middle of the first letter to that of the last,
    // each [inset] from its end of the text.
    final reach = half - inset / unitPx;
    if (mapLibre
        ? road.anchorAlong + moved - reach < 0 ||
              road.anchorAlong + moved + reach > road.lineLength
        : road.lineLength < textW * 1.15 / unitPx) {
      return false;
    }
    // Centred on its anchor, moved along the road just enough to stay on it.
    final middle = mapLibre
        ? road.anchorAlong
        : road.anchorAlong.clamp(half, road.lineLength - half);
    // The stretch the glyphs lie on, moved by the offset, whose bends are
    // weighed; the name is laid out from its anchor in the middle.
    final from = math.max(0.0, middle - half + math.min(0, moved));
    final to = math.min(road.lineLength, middle + half + math.max(0, moved));
    var walked = 0.0;
    var ax = 0.0, ay = 0.0, bx = 0.0, by = 0.0;
    var first = -1;
    var last = -1;
    final n = line.length ~/ 2;
    for (var i = 1; i < n; i++) {
      final x0 = line[i * 2 - 2];
      final y0 = line[i * 2 - 1];
      final dx = line[i * 2] - x0;
      final dy = line[i * 2 + 1] - y0;
      final seg = math.sqrt(dx * dx + dy * dy);
      if (seg == 0) continue;
      if (first < 0 && walked + seg >= from) {
        final t = (from - walked) / seg;
        ax = x0 + dx * t;
        ay = y0 + dy * t;
        first = i;
      }
      if (walked + seg >= to) {
        final t = (to - walked) / seg;
        bx = x0 + dx * t;
        by = y0 + dy * t;
        last = i;
        break;
      }
      walked += seg;
    }
    if (first < 0 || last < 0) return false;
    final cx = bx - ax;
    final cy = by - ay;
    final chord = math.sqrt(cx * cx + cy * cy);
    if (chord == 0) return false;
    final limit = textH * 0.3 / unitPx;
    for (var i = first; i < last; i++) {
      final px = line[i * 2] - ax;
      final py = line[i * 2 + 1] - ay;
      if (mapLibre || (px * cy - py * cx).abs() / chord > limit) {
        final bent =
            curved &&
            _bend(
              st,
              road,
              middle - half,
              middle + half,
              textH,
              unitPx,
              mapLibre ? double.infinity : maxBend,
              moved: moved,
            );
        if (bent && reach <= 0) {
          // MapLibre turns one letter alone by the stretch its anchor is on.
          final a = st.angle = road.anchorAngle;
          final step = 8 / _view.world;
          st
            ..headX = road.worldX - math.cos(a) * step
            ..headY = road.worldY - math.sin(a) * step
            ..tailX = road.worldX + math.cos(a) * step
            ..tailY = road.worldY + math.sin(a) * step;
        }
        return bent;
      }
    }
    st.curve = null;
    var angle = math.atan2(cy, cx);
    // MapLibre's names keep the direction of their line, by whose side a
    // text-offset goes.
    if (!mapLibre) {
      if (angle > math.pi / 2) angle -= math.pi;
      if (angle < -math.pi / 2) angle += math.pi;
    }
    // The anchor's point on the straight stretch, which the name, moved by
    // its offset in its layout, is drawn from.
    final at = to > from ? (middle - from) / (to - from) : 0.5;
    st
      ..angle = angle
      ..worldX = road.tileX + (ax + cx * at) / tileExtent * road.tileSpan
      ..worldY = road.tileY + (ay + cy * at) / tileExtent * road.tileSpan;
    return true;
  }

  /// Whether a name along [road] kept upright reads against the road's own
  /// direction at its anchor, which turns its offset along the road round.
  bool flipsAt(TileLabel road, {bool down = false}) =>
      _view.runsBack(road.worldX, road.worldY, road.anchorAngle, down: down);

  /// Whether a name [length] pixels long on [road] rises more than it runs
  /// on the screen, from its first glyph to its last, as MapLibre's
  /// `requiresOrientationChange` asks before it writes the name downwards.
  bool rises(TileLabel road, double length) {
    final line = Float64List.fromList(road.tile.line!);
    final unit = road.tileSpan / tileExtent;
    final half = math.max(length / 2 / (unit * _view.world), 1.0);
    void project(double along) {
      pointAlong(line, along, _at);
      _view.project(road.tileX + _at[0] * unit, road.tileY + _at[1] * unit);
    }

    project(math.max(0, road.anchorAlong - half));
    final x = _view.x, y = _view.y, front = _view.depth > 0;
    project(math.min(road.lineLength, road.anchorAlong + half));
    return front &&
        _view.depth > 0 &&
        (_view.y - y).abs() > (_view.x - x).abs();
  }

  /// The sharpest turn between two neighbouring slices of a bent name.
  static const double _maxBend = 0.42;

  /// Remembers the road around [from]..[to] tile units from its start as the
  /// path the text bends along, with as much road again on either side so
  /// the text has room when the zoom changes. False when the road turns too
  /// sharply under the text.
  bool _bend(
    LabelState st,
    TileLabel road,
    double from,
    double to,
    double textH,
    double unitPx,
    double? maxBend, {
    double moved = 0,
  }) {
    final line = road.tile.line!;
    final room = (to - from) / 2;
    final lo = from + math.min(0, moved) - room;
    final hi = to + math.max(0, moved) + room;
    final unit = road.tileSpan / tileExtent;
    final path = <double>[];
    var walked = 0.0;
    var before = 0.0;
    final n = line.length ~/ 2;
    for (var i = 1; i < n; i++) {
      final x0 = line[i * 2 - 2];
      final y0 = line[i * 2 - 1];
      final dx = line[i * 2] - x0;
      final dy = line[i * 2 + 1] - y0;
      final seg = math.sqrt(dx * dx + dy * dy);
      if (seg == 0) continue;
      if (walked + seg >= lo && walked <= hi) {
        if (path.isEmpty) {
          before = walked;
          path
            ..add(road.tileX + x0 * unit)
            ..add(road.tileY + y0 * unit);
        }
        path
          ..add(road.tileX + (x0 + dx) * unit)
          ..add(road.tileY + (y0 + dy) * unit);
      }
      walked += seg;
    }
    if (path.length < 4) return false;
    st
      ..curve = Float64List.fromList(path)
      ..curveMid = ((from + to) / 2 - before) * unit;
    final count = math.max(2, ((to - from) * unitPx / (textH * 0.7)).ceil());
    final strips = this.strips(st, count, (to - from) / count * unit);
    final limit = maxBend ?? _maxBend;
    for (var i = 1; i < count; i++) {
      var turn = (strips[i * 3 + 2] - strips[i * 3 - 1]).abs();
      if (turn > math.pi) turn = 2 * math.pi - turn;
      if (turn > limit) {
        st.curve = null;
        return false;
      }
    }
    final last = (count - 1) * 3;
    pointAlong(st.curve!, st.curveMid, _at);
    st
      ..headX = strips[0]
      ..headY = strips[1]
      ..tailX = strips[last]
      ..tailY = strips[last + 1]
      ..angle = math.atan2(
        strips[last + 1] - strips[1],
        strips[last] - strips[0],
      )
      ..worldX = _at[0]
      ..worldY = _at[1];
    return true;
  }

  Float64List _strips = Float64List(96);
  final Float64List _at = Float64List(3);

  /// The middle and angle of each of [count] slices of a bent name, [step]
  /// apart along its road, as x, y and angle in turn.
  Float64List strips(LabelState st, int count, double step) {
    if (_strips.length < count * 3) _strips = Float64List(count * 6);
    layStrips(st.curve!, st.curveMid, count, step, _strips);
    return _strips;
  }

  /// How many slices a bent text [textW] by [textH] pixels is cut into.
  static int stripCount(double textW, double textH) =>
      math.max(2, (textW / (textH * 0.7)).ceil());

  /// Whether, with [check], a bent name runs into something already
  /// placed; when it does not, with [add], it takes its space.
  bool curveHits(
    LabelState st,
    double textW,
    double textH,
    double reach, {
    required bool check,
    required bool add,
    double lift = 0,
  }) {
    if (!check && !add) return false;
    final count = stripCount(textW, textH);
    final (screen, mid) = _view.onScreen(st.curve!, st.curveMid);
    final line = offsetPath(screen, mid, lift);
    final step = textW / count;
    if (_slices.length < count * 2) _slices = Float64List(count * 4);
    for (var j = 0; j < count; j++) {
      line.at((j + 0.5 - count / 2) * step, _at);
      final x = _at[0], y = _at[1];
      if (check && _boxes.hits(x - reach, y - reach, x + reach, y + reach)) {
        return true;
      }
      _slices
        ..[j * 2] = x
        ..[j * 2 + 1] = y;
    }
    if (add) {
      for (var j = 0; j < count; j++) {
        final x = _slices[j * 2], y = _slices[j * 2 + 1];
        _boxes.add(x - reach, y - reach, x + reach, y + reach);
      }
    }
    return false;
  }

  Float64List _slices = Float64List(64);

  /// Whether a name the same as [st]'s is placed closer than [distance]
  /// logical pixels already, or than vmap's own distance without one.
  /// With [sameLayer], only names of [st]'s own style layer count, as
  /// MapLibre's cross-tile index matches a symbol within its layer.
  bool nearSame(LabelState st, [double? distance, bool sameLayer = false]) {
    final world = _view.world;
    final text = st.candidate.text;
    final most = distance ?? _repeatDistance;
    final layer = _layerOf(st);
    for (final other in _placed[text] ?? const <LabelState>[]) {
      if (sameLayer && _layerOf(other) != layer) continue;
      final dx = (other.worldX - st.worldX) * world;
      final dy = (other.worldY - st.worldY) * world;
      if (dx * dx + dy * dy < most * most) {
        return true;
      }
    }
    return false;
  }

  static int _layerOf(LabelState st) => switch (st.candidate) {
    TileLabel(:final tile) => tile.layer,
    _ => -1,
  };
}
