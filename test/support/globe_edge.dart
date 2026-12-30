import 'dart:math' as math;

import 'package:vmap/src/camera/globe.dart';
import 'package:vmap/src/camera/view.dart';

/// Where [GlobeHorizon] has the edge in column [x] of the screen.
double edgeRow(MapView view, double x) {
  final horizon = view.globe!.horizon;
  final (_, cy, cz) = view.globe!.viewCentre;
  final far = math.sqrt(cy * cy + cz * cz);
  final d = view.cameraToCenterDistance;
  var above = -3.0 * view.height, below = view.height;
  for (var i = 0; i < 40; i++) {
    final y = (above + below) / 2;
    final rx = x - view.width / 2, ry = view.height / 2 - y;
    final z = (ry * cy - d * cz) / far, ahead = (-ry * cz - d * cy) / far;
    final angle = math.atan2(math.sqrt(rx * rx + ahead * ahead), z);
    angle > horizon.angleAt(math.atan2(rx, ahead)) ? above = y : below = y;
  }
  return below;
}
