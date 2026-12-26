import 'dart:typed_data';

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:vmap/vmap.dart';

/// Draws a map that needs no network with Flutter GPU, on the device the test
/// runs on, and reads the picture back:
///
///     flutter test integration_test -d linux
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the GPU draws ground, a fill, a standing building and a label', (
    tester,
  ) async {
    final errors = <VmapError>[];
    final picture = GlobalKey();
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: SizedBox.square(
            dimension: 300,
            child: RepaintBoundary(
              key: picture,
              child: Vmap(
                initialCamera: const VmapCamera(
                  center: LatLng(0, 0),
                  zoom: 16,
                  pitch: 50,
                ),
                style: VmapStyle.json(_style),
                attribution: false,
                onError: errors.add,
              ),
            ),
          ),
        ),
      ),
    );

    late Map<String, int> found;
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 500));
      final boundary =
          picture.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage();
      found = _count((await image.toByteData())!);
      image.dispose();
      if (found.values.every((n) => n > 100)) break;
    }
    debugPrint('map_draws: $found, errors: $errors');
    expect(errors, isEmpty);
    expect(found['ground'], greaterThan(500));
    expect(found['fill'], greaterThan(500));
    expect(found['building'], greaterThan(500));
    expect(found['label'], greaterThan(100));
  });
}

Map<String, int> _count(ByteData rgba) {
  var ground = 0, fill = 0, building = 0, label = 0;
  for (var i = 0; i < rgba.lengthInBytes; i += 4) {
    final r = rgba.getUint8(i);
    final g = rgba.getUint8(i + 1);
    final b = rgba.getUint8(i + 2);
    if (b > 200 && r < 60 && g < 60) ground++;
    if (g > 200 && r < 60 && b < 60) fill++;
    if (r > 60 && g < 40 && b < 40) building++;
    if (r > 200 && g > 200 && b > 200) label++;
  }
  return {'ground': ground, 'fill': fill, 'building': building, 'label': label};
}

Map<String, Object?> _square(double west, double east, double half) => {
  'type': 'Feature',
  'properties': <String, Object?>{},
  'geometry': {
    'type': 'Polygon',
    'coordinates': [
      [
        [west, -half],
        [east, -half],
        [east, half],
        [west, half],
        [west, -half],
      ],
    ],
  },
};

final _style = <String, Object?>{
  'version': 8,
  'sources': {
    'park': {'type': 'geojson', 'data': _square(-0.002, -0.0007, 0.001)},
    'town': {
      'type': 'geojson',
      'data': {
        'type': 'Feature',
        'properties': <String, Object?>{},
        'geometry': {
          'type': 'Point',
          'coordinates': [0.0012, -0.0008],
        },
      },
    },
    'tower': {'type': 'geojson', 'data': _square(-0.0004, 0.0004, 0.0004)},
  },
  'layers': [
    {
      'id': 'ground',
      'type': 'background',
      'paint': {'background-color': '#0000ff'},
    },
    {
      'id': 'park',
      'type': 'fill',
      'source': 'park',
      'paint': {'fill-color': '#00ff00'},
    },
    {
      'id': 'tower',
      'type': 'fill-extrusion',
      'source': 'tower',
      'paint': {'fill-extrusion-color': '#ff0000', 'fill-extrusion-height': 60},
    },
    {
      'id': 'town',
      'type': 'symbol',
      'source': 'town',
      'layout': {'text-field': 'vmap', 'text-size': 30},
      'paint': {'text-color': '#ffffff'},
    },
  ],
};
