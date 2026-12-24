import 'dart:math' as math;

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

  /// Starts a placement's budget, [scale] times [budgetMicros].
  void startPass({int scale = 1}) {
    _spent = 0;
    _budget = budgetMicros * scale;
  }

  /// Takes this frame's [view] and the [tiles] on screen. Buildings count
  /// once the zoom is in their layer's range.
  ///
  /// Nothing is worked out until a placement asks: most frames place none.
  void update(
    MapView view,
    Iterable<TileDraw> tiles,
    StyleSheet sheet,
    double styleZoom,
  ) => _pending = () => _update(view, tiles, sheet, styleZoom);

  void Function()? _pending;

  void _settle() {
    final update = _pending;
    _pending = null;
    update?.call();
  }

  void _update(
    MapView view,
    Iterable<TileDraw> tiles,
    StyleSheet sheet,
    double styleZoom,
  ) {
    _buildings.clear();
    _view = view;
    _stamp = 0;
    if (view.pitch < 15) return;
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
    _perMetre = perMetreAt(view);
    _stamp = Object.hash(eye.x, eye.y, eye.height, _buildings.length);
  }

  /// Which camera and buildings the answers of [hides] hold for: an answer
  /// found for the same value still stands.
  int get view {
    _settle();
    return _stamp;
  }

  int _stamp = 0;

  /// Whether a building hides the ground point [wx], [wy], in fractions of
  /// the world, or null once this placement's budget is spent.
  bool? hides(double wx, double wy) {
    _settle();
    final view = _view;
    if (view == null || _buildings.isEmpty) return false;
    if (_spent > _budget) return null;
    final started = _clock.elapsedMicroseconds;
    final hidden = _hides(view, wx, wy);
    _spent += _clock.elapsedMicroseconds - started;
    return hidden;
  }

  bool _hides(MapView view, double wx, double wy) {
    final px = wx * view.worldSize, py = wy * view.worldSize;
    final eye = view.eye;
    final dx = eye.x - px, dy = eye.y - py;
    final ground = math.sqrt(dx * dx + dy * dy);
    if (ground < 1) return false;
    final slope = eye.height / ground;
    final ux = dx / ground, uy = dy / ground;
    var standing = 0.0;
    for (final (d, e) in _buildings) {
      final grid = e.index;
      final scale = tileExtent / d.size;
      final ax = (px - view.worldSize * _left(d)) * scale;
      final ay = (py - view.worldSize * _top(d)) * scale;
      final roof = grid.roofAt(e.walls, e.info, ax, ay);
      if (roof * _perMetre > standing) standing = roof * _perMetre;
    }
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

  double _left(TileDraw d) => d.tile.id.x / (1 << d.tile.id.z);
  double _top(TileDraw d) => d.tile.id.y / (1 << d.tile.id.z);
}
