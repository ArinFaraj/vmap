import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:vector_math/vector_math_64.dart';
import 'package:vmap/custom_layer.dart';
import 'package:vmap/src/camera/mercator.dart';
import 'package:vmap/src/camera/view.dart';
import 'package:vmap/vmap.dart' show LatLng;
import 'package:vmap_scene/src/standing.dart';
import 'package:vmap_scene/vmap_scene.dart';

const _here = LatLng(48.86, 2.34);

VmapCustomFrame _frame({double pitch = 0, double zoom = 18}) {
  final view = MapView(
    centerX: worldX(_here.longitude),
    centerY: worldY(_here.latitude),
    zoom: zoom,
    width: 800,
    height: 600,
    pitch: pitch,
  );
  final origin = ui.Offset(
    view.centerX * view.worldSize,
    view.centerY * view.worldSize,
  );
  // ignore: invalid_use_of_internal_member
  return VmapCustomFrame(
    view: view,
    origin: origin,
    clip: view.clipMatrix(originX: origin.dx, originY: origin.dy),
    emplace: (_) => throw UnimplementedError(),
    pixelRatio: 1,
    sampleCount: 1,
    colorFormat: PixelFormat.r8g8b8a8UNormInt,
    sunDirection: Vector3(0, 1, 0),
    sunColor: const ui.Color(0xFFFFFFFF),
    sunIntensity: 0.5,
    sunLight: Vector3.all(1),
    skyLight: Vector3.all(0.4),
    groundLight: Vector3.all(0.4),
  );
}

List<double> _row(Standing standing, int i) => [
  for (var k = 0; k < Standing.floats; k++)
    standing.bytes.getFloat32((i * Standing.floats + k) * 4, Endian.host),
];

/// Where a point of the model lands, across and up from the middle.
(double, double) _seen(List<double> row, double x, double y, double z) {
  double at(int k) =>
      row[k] * x + row[k + 4] * y + row[k + 8] * z + row[k + 12];
  return (at(0) / at(3), at(1) / at(3));
}

void main() {
  test('a heading turns the front clockwise from north', () {
    final standing = Standing();
    for (final (heading, x, y) in const [
      (0.0, 0, 1),
      (90.0, 1, 0),
      (180.0, 0, -1),
      (270.0, -1, 0),
    ]) {
      standing.stand(
        [VmapModelPlace(_here, heading: heading)],
        _frame(),
        Vector3.zero(),
        3,
      );
      final (ahead, up) = _seen(_row(standing, 0), 0, 0, 10);
      expect(ahead.abs() < 1e-3 ? 0 : ahead.sign, x, reason: '$heading');
      expect(up.abs() < 1e-3 ? 0 : up.sign, y, reason: '$heading');
    }
  });

  test('its left is on the left, and a climb raises its front', () {
    final left = Standing.turnOf(const VmapModelPlace(_here));
    expect(left.transformed(Vector3(1, 0, 0)).x, closeTo(-1, 1e-9));
    expect(left.determinant(), closeTo(1, 1e-9));
    final climbs = Standing.turnOf(
      const VmapModelPlace(_here, heading: 40, pitch: 30),
    );
    expect(climbs.transformed(Vector3(0, 0, 1)).z, closeTo(0.5, 1e-9));
    final leans = Standing.turnOf(const VmapModelPlace(_here, roll: 30));
    expect(leans.transformed(Vector3(-1, 0, 0)).z, closeTo(-0.5, 1e-9));
  });

  test('the sun and the eye are where the model sees them', () {
    final standing = Standing();
    standing.stand(
      const [VmapModelPlace(_here, heading: 90, scale: 2)],
      _frame(),
      Vector3.zero(),
      3,
    );
    final row = _row(standing, 0);
    expect(row[16], closeTo(1, 1e-6));
    expect(row.sublist(19, 22), [0, 1, 0]);
    final metres = 600 * 1.5 * 156543.03 / 2 / 262144 * 0.65792;
    expect(row[22], closeTo(0, 0.01));
    expect(row[23], closeTo(metres / 2, metres * 0.01));
    expect(row[24], closeTo(0, 0.01));
  });

  test('those out of view are left out and the large ones come first', () {
    final standing = Standing();
    LatLng north(double metres) =>
        LatLng(_here.latitude + metres / 111195, _here.longitude);
    standing.stand(
      [
        VmapModelPlace(north(400), tint: const ui.Color(0xFF000000)),
        VmapModelPlace(north(-20000)),
        VmapModelPlace(north(90000)),
        const VmapModelPlace(_here),
      ],
      _frame(pitch: 70, zoom: 16),
      Vector3.zero(),
      5,
    );
    expect(standing.count, 2);
    expect(standing.shaded, 1);
    expect(_row(standing, 0)[25], 1);
    expect(_row(standing, 1)[25], 0);
    standing.stand(
      [const VmapModelPlace(_here), VmapModelPlace(north(400))],
      _frame(pitch: 70, zoom: 16),
      Vector3.zero(),
      5,
      farFirst: true,
    );
    expect(_row(standing, 0)[15], greaterThan(_row(standing, 1)[15]));
  });
}
