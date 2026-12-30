import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import '../camera/mercator.dart';
import '../camera/view.dart';
import '../terrain/terrain.dart' show perMetreAt;
import 'places.dart';

/// The uniform block the shaders of routes and moving things read, as
/// moving.glsl lays it out.
class GroundBlock {
  final Float32List _out = Float32List(72);
  late final ByteData bytes = ByteData.sublistView(_out);

  /// The layer's own part.
  late final Float32List own = Float32List.sublistView(_out, 48);

  /// The world the block draws in, counted from the map's own.
  void world(MapView view, int copy) => _out[36] = Places.columnCode(
    (view.centerX * Places.cells).floorToDouble() - copy * Places.cells,
  );

  /// Writes the frame of [view] drawn through [clip], from world pixels less
  /// [origin], where [pixel] pixels at the centre make one drawn. With [flat]
  /// the ground is drawn from above, whatever [view] shows.
  void write(
    MapView view,
    ui.Offset origin,
    Float64List clip,
    double pixel, {
    bool flat = false,
    double seconds = 0,
    bool raised = false,
  }) {
    final out = _out;
    final x = view.centerX * view.worldSize - origin.dx;
    final y = view.centerY * view.worldSize - origin.dy;
    final perMetre = perMetreAt(view);
    for (var r = 0; r < 4; r++) {
      out[r] = clip[r];
      out[4 + r] = clip[4 + r];
      out[8 + r] = clip[8 + r] * perMetre;
      out[12 + r] = clip[r] * x + clip[4 + r] * y + clip[12 + r];
    }
    final globe = flat ? null : view.globe;
    if (globe != null) {
      final unit = 1 / view.cameraToCenterDistance;
      for (var i = 0; i < 16; i++) {
        out[16 + i] = globe.matrix[i] * unit;
      }
      out.setAll(32, globe.plane);
    }
    final cx = view.centerX * Places.cells, cy = view.centerY * Places.cells;
    world(view, 0);
    out
      ..[37] = cy.floorToDouble()
      ..[38] = cx - cx.floorToDouble()
      ..[39] = cy - cy.floorToDouble()
      ..[40] = view.worldSize / Places.cells
      ..[41] = globe?.transition ?? 0
      ..[42] = math.cos(latitudeAt(view.centerY) * math.pi / 180)
      ..[43] = pixel
      ..[44] = 2 / view.width
      ..[45] = 2 / view.height
      ..[46] = seconds
      ..[47] = raised
          ? 1
          : globe?.hasOwnEdge ?? false
          ? -1
          : 0;
  }
}

/// The ground [view] shows, in fractions of the world, its x running on past
/// the world's edges.
ui.Rect groundInView(MapView view) {
  var left = double.infinity, top = double.infinity;
  var right = -double.infinity, bottom = -double.infinity;
  for (final p in view.ground()) {
    left = math.min(left, p.x);
    right = math.max(right, p.x);
    top = math.min(top, p.y);
    bottom = math.max(bottom, p.y);
  }
  final world = view.worldSize;
  return ui.Rect.fromLTRB(
    left / world,
    top / world,
    right / world,
    bottom / world,
  );
}

/// The worlds, counted from the map's own, in which something from [left] to
/// [right] lies within [ground].
Iterable<int> worldsOf(ui.Rect ground, double left, double right) sync* {
  final last = (ground.right - left).floor();
  for (var k = (ground.left - right).ceil(); k <= last; k++) {
    yield k;
  }
}
