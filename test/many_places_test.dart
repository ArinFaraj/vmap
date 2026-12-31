import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/widget/vmap_controller.dart' show VmapControllerHost;
import 'package:vmap/vmap.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('many places at once are where each of them is by itself', () {
    final map = VmapController(
      const VmapCamera(
        center: LatLng(52.09, 5.12),
        zoom: 14,
        bearing: 30,
        pitch: 80,
      ),
    );
    addTearDown(map.dispose);
    final places = [
      for (var i = -50; i <= 50; i++) LatLng(52.09 + i * 1e-3, 5.12 + i * 1e-4),
    ];
    expect(map.toScreenAll(places), everyElement(isNaN));

    map.layout(const Size(400, 800), flat: false);
    final into = Float32List(places.length * 2);
    expect(map.toScreenAll(places, into), same(into));
    var hidden = 0;
    for (final (i, place) in places.indexed) {
      final x = into[i * 2], y = into[i * 2 + 1];
      if (map.toScreen(place) case final at?) {
        expect(x, closeTo(at.dx, at.dx.abs() * 1e-6 + 1e-3));
        expect(y, closeTo(at.dy, at.dy.abs() * 1e-6 + 1e-3));
      } else {
        hidden++;
        expect(x, isNaN);
        expect(y, isNaN);
      }
    }
    expect(hidden, inInclusiveRange(1, places.length - 1));
    expect(map.toScreenAll(places, Float32List(3)), hasLength(202));
  });
}
