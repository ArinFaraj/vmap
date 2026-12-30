@TestOn('browser')
library;

import 'package:flutter/foundation.dart' show kIsWasm;
import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/widget/map_showing.dart';
import 'package:vmap/src/widget/page_plane_web.dart' show mapShowing;
import 'package:web/web.dart' as web;

void main() {
  test('a map waits a frame for its markers only where Flutter has a thread '
      'of its own', () {
    final threaded = kIsWasm && web.window.crossOriginIsolated;
    expect(
      mapShowing(mapOnCanvas: false, widgetsOverMap: true),
      threaded ? MapShowing.pageWithCanvas : MapShowing.page,
    );
  });
}
