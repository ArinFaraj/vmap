import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/camera/bounds.dart';
import 'package:vmap/src/camera/mercator.dart';
import 'package:vmap/src/tiles/offline.dart';
import 'package:vmap/vmap.dart';

const _fiji = VmapBounds(LatLng(-20, 176), LatLng(-15, -178));

void main() {
  group('the smallest bounds around points', () {
    test('cross the 180th meridian where that is shorter', () {
      expect(
        VmapBounds.around(const [LatLng(-17, 179), LatLng(-18, -179)]),
        const VmapBounds(LatLng(-18, 179), LatLng(-17, -179)),
      );
      expect(
        VmapBounds.around(const [
          LatLng(-17, 170),
          LatLng(-18, -160),
          LatLng(-16, 179),
          LatLng(-16, -175),
        ]),
        const VmapBounds(LatLng(-18, 170), LatLng(-16, -160)),
      );
    });

    test('stay on one side where that is shorter', () {
      expect(
        VmapBounds.around(const [LatLng(36, 44), LatLng(48, 2), LatLng(1, 20)]),
        const VmapBounds(LatLng(1, 2), LatLng(48, 44)),
      );
      expect(
        VmapBounds.around(const [LatLng(36, 44)]),
        const VmapBounds(LatLng(36, 44), LatLng(36, 44)),
      );
    });

    test('hold the whole world between its two edges', () {
      expect(
        VmapBounds.around(const [LatLng(-85, -180), LatLng(85, 180)]),
        const VmapBounds(LatLng(-85, -180), LatLng(85, 180)),
      );
    });

    test('need a point', () {
      expect(() => VmapBounds.around(const []), throwsArgumentError);
    });
  });

  test('an area over the 180th meridian is framed there', () {
    final controller = VmapController();
    addTearDown(controller.dispose);
    final camera = controller.cameraFor(_fiji);
    expect(camera.center.longitude, closeTo(179, 1e-6));
    final same = controller.cameraFor(
      const VmapBounds(LatLng(-20, 6), LatLng(-15, 12)),
    );
    expect(camera.zoom, closeTo(same.zoom, 1e-9));
    expect(camera.center.latitude, closeTo(same.center.latitude, 1e-9));
    final padded = controller.cameraFor(
      _fiji,
      padding: const EdgeInsets.only(left: 100),
    );
    expect(padded.center.longitude.abs(), greaterThan(177));
  });

  test('tile columns run on over the 180th meridian, each once', () {
    expect(tileColumns(1, 60, 2), [2]);
    expect(tileColumns(-180, 180, 1), [0, 1]);
    expect(tileColumns(176, -178, 0), [0]);
    expect(tileColumns(176, -178, 1), [1, 0]);
    expect(tileColumns(176, -178, 7), [126, 127, 0]);
    expect(tileColumns(10, 9, 2), [2, 3, 0, 1]);
    expect(tileColumn(176, 7), 126);
  });

  testWidgets('an area over the 180th meridian finds what is on both sides', (
    tester,
  ) async {
    Map<String, Object?> spot(String name, double longitude) => {
      'type': 'Feature',
      'properties': {'name': name},
      'geometry': {
        'type': 'Point',
        'coordinates': [longitude, -17],
      },
    };
    final controller = VmapController(
      const VmapCamera(center: LatLng(-17, 179), zoom: 5),
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Vmap(
          controller: controller,
          rendering: const VmapRenderOptions(renderer: VmapRenderer.canvas),
          style: VmapStyle.json({
            'version': 8,
            'sources': {
              'spots': {
                'type': 'geojson',
                'data': {
                  'type': 'FeatureCollection',
                  'features': [
                    spot('west', 178),
                    spot('east', -179),
                    spot('far', 0),
                  ],
                },
              },
            },
            'layers': const [
              {'id': 'spots', 'type': 'circle', 'source': 'spots'},
            ],
          }),
        ),
      ),
    );
    for (var i = 0; i < 200; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 16));
      if (controller.engine!.stats.tilesDrawn > 0) break;
    }
    for (final zoom in const [0.0, 5.0]) {
      controller.camera = controller.camera.copyWith(zoom: zoom);
      await tester.pump();
      final found = (await tester.runAsync(
        () => controller.featuresIn(_fiji),
      ))!;
      expect({for (final f in found) f.properties['name']}, {'west', 'east'});
    }
  });
}
