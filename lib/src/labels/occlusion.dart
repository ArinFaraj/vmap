import 'dart:math' as math;
import 'dart:typed_data';

import '../tiles/extrusion.dart';
import '../terrain/terrain.dart' show perMetreAt;
import '../style/style_model.dart';
import '../tiles/built_tile.dart';
import '../tiles/tiles.dart';
import '../camera/view.dart';

/// Whether the buildings on screen hide a point on the ground from the
/// camera of a tilted map, so a label behind one fades out as Apple's and
/// Google's maps do. A label inside a building stands on its roof.
///
/// Walks the line from the point toward the camera only as far as the
/// tallest building near it could reach over the line, and tests the walls
/// of the buildings beside that stretch.
class BuildingOcclusion {
  MapView? _view;
  final List<(TileDraw, BuiltExtrusion)> _buildings = [];
  double _perMetre = 0;
  final Stopwatch _clock = Stopwatch()..start();
  int _spent = 0, _budget = budgetMicros;

  /// Time one placement may spend asking; past it, the rest are asked in
  /// the next placement. Only the asking counts, not the placing around
  /// it, or a placement slow on its own would never ask anything.
  static const budgetMicros = 1500;

  /// Starts a placement: its budget is [scale] times [budgetMicros], and its
  /// answers are for the view of the last [update], however many frames it
  /// takes.
  void startPass({int scale = 1}) {
    final update = _pending;
    _pending = null;
    update?.call();
    _spent = 0;
    _budget = budgetMicros * scale;
  }

  /// Gives the placement last started another [micros] to ask in.
  void askOn(int micros) {
    _spent = 0;
    _budget = micros;
  }

  /// Takes this frame's [view] and the [tiles] on screen. Buildings count
  /// once the zoom is in their layer's range, [standing] times as tall as
  /// their tiles say, and not at all at 0.
  ///
  /// Nothing is worked out until a placement starts: most frames start none.
  void update(
    MapView view,
    Iterable<TileDraw> tiles,
    StyleSheet sheet,
    double styleZoom, {
    double standing = 1,
  }) => _pending = () => _update(view, tiles, sheet, styleZoom, standing);

  void Function()? _pending;

  void _update(
    MapView view,
    Iterable<TileDraw> tiles,
    StyleSheet sheet,
    double styleZoom,
    double standing,
  ) {
    _buildings.clear();
    _view = view;
    _stamp = 0;
    if (view.pitch < 15 || standing <= 0) return;
    final eye = view.eye;
    final shown = {
      for (final layer in sheet.extrusions)
        if (styleZoom >= layer.minZoom && styleZoom < layer.maxZoom)
          layer.bucket,
    };
    if (shown.isEmpty) return;
    for (final d in tiles) {
      for (final e in d.tile.extrusions) {
        if (shown.contains(e.bucket)) _buildings.add((d, e));
      }
    }
    _perMetre = perMetreAt(view) * standing;
    _standing = Object.hashAll([
      for (final (_, e) in _buildings) identityHashCode(e),
    ]);
    _stamp = Object.hash(eye.x, eye.y, eye.height, _standing, _perMetre);
  }

  /// Which camera and buildings the answers of [hides] hold for: an answer
  /// found for the same value still stands.
  int get view => _stamp;

  int _stamp = 0;

  /// Which buildings stand, whatever the camera.
  int _standing = 0;

  /// Whether a building hides the ground point [wx], [wy], in fractions of
  /// the world, or null once this placement's budget is spent. [on]
  /// remembers the roof the point is under between placements.
  bool? hides(double wx, double wy, RoofUnder on) {
    final view = _view;
    if (view == null || _buildings.isEmpty) return false;
    if (_spent > _budget) return null;
    final started = _clock.elapsedMicroseconds;
    final hidden = _hides(view, wx, wy, on);
    _spent += _clock.elapsedMicroseconds - started;
    return hidden;
  }

  /// Whether buildings hide enough of a name on the ground to leave it out:
  /// two of [points], x and y in turn in fractions of the world. Null once
  /// this placement's budget is spent.
  bool? hidesName(Float64List points) {
    final view = _view;
    if (view == null || _buildings.isEmpty) return false;
    if (_spent > _budget) return null;
    final started = _clock.elapsedMicroseconds;
    var hidden = 0;
    for (var i = 0; i < points.length && hidden < 2; i += 2) {
      if (_hides(view, points[i], points[i + 1], null)) hidden++;
    }
    _spent += _clock.elapsedMicroseconds - started;
    return hidden > 1;
  }

  /// [on] is null for what lies on the ground, also under a roof.
  bool _hides(MapView view, double wx, double wy, RoofUnder? on) {
    final px = wx * view.worldSize, py = wy * view.worldSize;
    final eye = view.eye;
    final dx = eye.x - px, dy = eye.y - py;
    final ground = math.sqrt(dx * dx + dy * dy);
    if (ground < 1) return false;
    final slope = eye.height / ground;
    final ux = dx / ground, uy = dy / ground;
    if (on != null && on.buildings != _standing) {
      on
        ..buildings = _standing
        ..metres = _roofAt(view, px, py);
    }
    final standing = (on?.metres ?? 0) * _perMetre;
    for (final (d, e) in _buildings) {
      final grid = e.index;
      final reach = math.min(
        ground,
        (grid.tallest * _perMetre - standing) / slope,
      );
      if (reach <= 0) continue;
      final scale = tileExtent / d.size;
      final ax = (px - view.worldSize * _left(d)) * scale;
      final ay = (py - view.worldSize * _top(d)) * scale;
      final bx = ax + ux * reach * scale, by = ay + uy * reach * scale;
      if (grid.blocks(
        e.walls,
        e.info,
        ax,
        ay,
        bx,
        by,
        standing,
        slope,
        scale,
        _perMetre,
      )) {
        return true;
      }
    }
    return false;
  }

  /// The height in metres of the roof over the world pixel [px], [py], 0 out
  /// in the open.
  double _roofAt(MapView view, double px, double py) {
    var roof = 0.0;
    for (final (d, e) in _buildings) {
      final scale = tileExtent / d.size;
      final x = (px - view.worldSize * _left(d)) * scale;
      final y = (py - view.worldSize * _top(d)) * scale;
      roof = math.max(roof, e.index.roofAt(e.walls, e.info, x, y));
    }
    return roof;
  }

  double _left(TileDraw d) => d.tile.id.x / (1 << d.tile.id.z);
  double _top(TileDraw d) => d.tile.id.y / (1 << d.tile.id.z);
}

/// The roof over a point: its height in metres, and which buildings it was
/// found among.
class RoofUnder {
  double metres = 0;
  int buildings = 0;
}
