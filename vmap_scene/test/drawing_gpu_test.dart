@Tags(['gpu'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap_scene/vmap_scene.dart';

import 'support/scene.dart';

void main() {
  test('the car', () async {
    await Scene.setUp();
    final scene = Scene(zoom: 20.5, multisample: true, width: 900, height: 600);
    addTearDown(scene.dispose);
    final layer = VmapModelLayer(
      car,
      places: [
        VmapModelPlace(placeAt(2000, 2160), heading: 250),
        VmapModelPlace(placeAt(2085, 2130), heading: 60),
        VmapModelPlace(placeAt(2048, 1960), heading: 90),
      ],
    );
    await scene.paint([layer], save: 'car');
    expect(scene.errors, isEmpty);
  });
}
