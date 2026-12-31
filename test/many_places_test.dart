import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/camera/map_camera.dart' show CameraGeometry;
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

  VmapController laid(VmapCamera camera) {
    final map = VmapController(camera);
    addTearDown(map.dispose);
    return map..layout(const Size(400, 800), flat: false);
  }

  test('places in world coordinates also have their distance', () {
    const middle = LatLng(52.09, 5.12);
    final places = [
      for (var i = 0; i < 40; i++) LatLng(52.08 + i * 1e-3, 5.12),
    ];
    final world = VmapController.toWorldAll(places);
    expect(VmapController.toWorldAll(places, world), same(world));

    final unlaid = VmapController(const VmapCamera(center: middle, zoom: 14));
    addTearDown(unlaid.dispose);
    expect(unlaid.worldToScreenAll(world), everyElement(isNaN));

    final map = laid(const VmapCamera(center: middle, zoom: 14, pitch: 60));
    final into = Float32List(places.length * 3);
    expect(map.worldToScreenAll(world, into), same(into));
    expect(map.worldToScreenAll(world, Float32List(3)), hasLength(120));
    final flat = map.toScreenAll(places);
    var shown = 0;
    var before = 0.0;
    for (var i = 0; i < places.length && !into[i * 3].isNaN; i++, shown++) {
      expect(into[i * 3], flat[i * 2]);
      expect(into[i * 3 + 1], flat[i * 2 + 1]);
      // The places go north, away from the camera.
      expect(into[i * 3 + 2], greaterThan(before));
      before = into[i * 3 + 2];
    }
    expect(shown, greaterThan(20));
    expect(into[10 * 3 + 2], closeTo(1, 1e-6));

    // As far apart as two places on the ground look there.
    const step = 1e-4;
    final across = map.worldToScreenAll(
      VmapController.toWorldAll([
        for (final latitude in [52.09, 52.1]) ...[
          LatLng(latitude, 5.12),
          LatLng(latitude, 5.12 + step),
        ],
      ]),
    );
    final near = across[3] - across[0], far = across[9] - across[6];
    expect(near / far, closeTo(across[8], 1e-2));
  });

  test('places past the horizon are not shown, however the camera rolls', () {
    // North of the middle, on and on.
    final world = VmapController.toWorldAll([
      for (var i = 1; i < 400; i++) LatLng(i * 1e-3, 0),
    ]);
    for (final roll in [0.0, 40.0, 180.0]) {
      final map = laid(
        VmapCamera(center: const LatLng(0, 0), zoom: 14, pitch: 60, roll: roll),
      );
      final at = map.worldToScreenAll(world);
      final view = map.camera.view(400, 800);
      final sky = view.rolled(200, view.skyY);
      var last = -1;
      for (var i = 0; i < at.length; i += 3) {
        if (!at[i].isNaN) last = i;
      }
      expect(last, inExclusiveRange(30, at.length - 3));
      // The last one shown is just short of the sky, and the rest are in it.
      final from = Offset(at[last], at[last + 1]) - Offset(sky.x, sky.y);
      expect(from.distance, lessThan(3));
      expect(at.skip(last + 3), everyElement(isNaN));
    }
  });

  test('straight down there is no horizon', () {
    final at = laid(const VmapCamera(center: LatLng(0, 0), zoom: 14))
        .worldToScreenAll(VmapController.toWorldAll(const [LatLng(1, 1)]));
    expect(at[2], 1);
  });

  test('a place across the edge of the world is by its nearest copy', () {
    final at = laid(
      const VmapCamera(center: LatLng(0, 179.99), zoom: 10),
    ).worldToScreenAll(VmapController.toWorldAll(const [LatLng(0, -179.99)]));
    expect(at[0], inExclusiveRange(200, 400));
    expect(at[1], closeTo(400, 1e-3));
  });
}
