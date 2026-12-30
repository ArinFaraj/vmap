@Tags(['gpu'])
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/moving.dart';
import 'package:vmap/vmap.dart';

import 'support/gpu.dart';
import 'support/tilt.dart';

void main() {
  testWidgets(
    'a map at rest draws solid buildings, however low they stand',
    skip: !hasGpu,
    (tester) async {
      final map = await TiltedMap.open(tester, cameraAt(0, zoom: 14.5));
      for (var i = 0; i < 40; i++) {
        await map.frame();
      }
      expect((await map.frame()).plan, greaterThan(0.02));
      map.controller.camera = cameraAt(45, zoom: 14.5);
      final looks = [for (var i = 0; i < 60; i++) await map.frame()];
      expect(looks.first.plan, greaterThan(0.01));
      expect(looks.last.plan, lessThan(0.001));
      expect(map.engine.stats.busy, isFalse);
      expect(tester.binding.hasScheduledFrame, isFalse);
      await map.close();
    },
  );

  testWidgets(
    'things of the app are whole over low buildings and hidden by high ones',
    skip: !hasGpu,
    (tester) async {
      final map = await TiltedMap.open(tester, cameraAt(50, zoom: 14.5));
      Future<double> blue(VmapFleet<int> fleet, double zoom) async {
        for (var column = -4; column < 4; column++) {
          fleet.move(
            column,
            LatLng(
              middle.latitude + 0.4 * 2e-4,
              middle.longitude + (column + 0.4) * 2.5e-4,
            ),
            color: const Color(0xFF0000FF),
          );
        }
        map.engine.customLayers = [fleet];
        map.controller.camera = cameraAt(50, zoom: zoom);
        for (var i = 0; i < 60; i++) {
          await map.frame();
        }
        return (await map.frame()).blue;
      }

      for (final (zoom, least, most) in const [
        (14.5, 0.98, 1.0),
        (17.0, 0.0, 0.5),
      ]) {
        final whole = await blue(VmapFleet(behindBuildings: 1), zoom);
        final seen = await blue(VmapFleet(), zoom);
        expect(whole, greaterThan(0.001));
        expect(seen / whole, inInclusiveRange(least, most), reason: '$zoom');
      }
      await map.close();
    },
  );
}
