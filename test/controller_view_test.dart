import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/widgets.dart';
import 'package:vmap/src/widget/vmap_controller.dart' show VmapControllerHost;
import 'package:vmap/vmap.dart';

void main() {
  test('the view an app draws with puts a place where the map does', () {
    final map = VmapController(
      const VmapCamera(
        center: LatLng(52.09, 5.12),
        zoom: 14,
        bearing: 30,
        pitch: 50,
      ),
    );
    addTearDown(map.dispose);
    map.layout(const Size(400, 800), flat: false);
    const place = LatLng(52.095, 5.125);

    final MapView view = map.view;
    view.projectTo(
      worldX(place.longitude) * view.worldSize,
      worldY(place.latitude) * view.worldSize,
    );

    expect(
      (Offset(view.outX, view.outY) - map.toScreen(place)!).distance,
      lessThan(1e-6),
    );
  });
}
