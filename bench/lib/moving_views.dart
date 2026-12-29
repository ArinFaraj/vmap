import 'dart:io';

import 'package:vmap/vmap.dart';

import 'fixed_views.dart' as views;
import 'traffic.dart';

/// The fixed views with a route and THINGS moving things over them, a sixtieth
/// of which hear of their next position in every frame, as if each did once a
/// second. Run by tool/fixed_views.sh --moving.
Future<void> main() {
  VmapEngine? last;
  late Traffic traffic;
  var before = 0.0;
  final count = int.parse(Platform.environment['THINGS'] ?? '1000');
  views.beforeFrame = (engine, from, at) {
    if (!identical(engine, last)) {
      last = engine;
      traffic = Traffic(from, count);
      engine.customLayers = traffic.layers;
    }
    traffic.drive(at);
    if (at != before) traffic.tell(count ~/ 60);
    before = at;
  };
  return views.main();
}
