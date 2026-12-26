import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:vector_math/vector_math_64.dart';
import 'package:vmap/src/camera/mercator.dart';
import 'package:vmap/src/camera/view.dart';
import 'package:vmap/src/gpu/gpu_shim/gpu.dart' as gpu;
import 'package:vmap/src/render/custom_layer.dart';
import 'package:vmap/src/terrain/dem_tile.dart';
import 'package:vmap/src/terrain/terrain.dart';
import 'package:vmap/src/tiles/tile_id.dart';

const _home = LatLng(36.1912, 44.0092);

MapView _view({
  double zoom = 15.5,
  double pitch = 55,
  double globeness = 0,
  LatLng at = _home,
}) => MapView(
  centerX: worldX(at.longitude),
  centerY: worldY(at.latitude),
  zoom: zoom,
  width: 800,
  height: 600,
  pitch: pitch,
  bearing: 37,
  globeness: globeness,
);

VmapCustomFrame _frame(MapView view, {Terrain? terrain}) {
  final origin = ui.Offset(
    view.centerX * view.worldSize + 90,
    view.centerY * view.worldSize - 40,
  );
  return VmapCustomFrame(
    view: view,
    origin: origin,
    clip: view.clipMatrix(originX: origin.dx, originY: origin.dy),
    terrain: terrain,
    emplace: (_) => throw UnimplementedError(),
    pixelRatio: 2,
    sampleCount: 1,
    colorFormat: gpu.PixelFormat.r8g8b8a8UNormInt,
    sunDirection: Vector3(0, 0, 1),
    sunColor: const ui.Color(0xFFFFFFFF),
    sunIntensity: 0.5,
    sunLight: Vector3.all(1),
    skyLight: Vector3.all(0.4),
    groundLight: Vector3.all(0.4),
  );
}

/// Where [matrix] puts a point [east], [north] and [up] metres off, in
/// logical pixels of [view].
ui.Offset _onScreen(
  MapView view,
  Matrix4 matrix, [
  double east = 0,
  double north = 0,
  double up = 0,
]) {
  final p = matrix.transform(Vector4(east, north, up, 1));
  expect(p.w, greaterThan(0));
  return ui.Offset(
    (p.x / p.w + 1) / 2 * view.width,
    (1 - p.y / p.w) / 2 * view.height,
  );
}

ui.Offset _projected(MapView view, LatLng at, [double metres = 0]) {
  view.projectAt(
    worldX(at.longitude) * view.worldSize,
    worldY(at.latitude) * view.worldSize,
    metres * perMetreAt(view),
  );
  return ui.Offset(view.outX, view.outY);
}

void _expectNear(ui.Offset a, ui.Offset b, double pixels) =>
    expect((a - b).distance, lessThan(pixels), reason: '$a against $b');

void main() {
  const near = LatLng(36.1925, 44.0111);
  const metres = Distance(roundResult: false);

  for (final (name, view, off) in [
    ('the flat map', _view(), 0.02),
    ('the globe', _view(zoom: 5, pitch: 30, globeness: 1), 0.5),
    ('a map turning into the globe', _view(zoom: 5, globeness: 0.5), 0.5),
  ]) {
    test('a place lands where $name puts it, on the ground and above it', () {
      final frame = _frame(view);
      for (final at in [_home, near, const LatLng(37, 45)]) {
        if (view.zoom > 10 && at.latitude == 37) continue;
        _expectNear(
          _onScreen(view, frame.matrixAt(at)!),
          _projected(view, at),
          off,
        );
        _expectNear(
          _onScreen(view, frame.matrixAt(at, height: 60)!),
          _projected(view, at, 60),
          off,
        );
      }
    });

    test('its metres run east, north and up on $name', () {
      final matrix = _frame(view).matrixAt(near)!;
      final far = view.zoom > 10 ? 100.0 : 2000.0;
      _expectNear(
        _onScreen(view, matrix, 0, far),
        _projected(view, metres.offset(near, far, 0)),
        1,
      );
      _expectNear(
        _onScreen(view, matrix, far),
        _projected(view, metres.offset(near, far, 90)),
        1,
      );
      _expectNear(
        _onScreen(view, matrix, 0, 0, far),
        _projected(view, near, far),
        1,
      );
    });
  }

  test('the far side of the globe has no place', () {
    final frame = _frame(_view(zoom: 1, pitch: 0, globeness: 1));
    expect(frame.matrixAt(_home), isNotNull);
    expect(frame.matrixAt(const LatLng(-36, -136)), isNull);
  });

  test('a place across the date line is the copy near the camera', () {
    final view = _view(at: const LatLng(0, 179.999));
    final matrix = _frame(view).matrixAt(const LatLng(0, -179.999))!;
    final at = _onScreen(view, matrix);
    _expectNear(
      at,
      _onScreen(view, _frame(view).matrixAt(const LatLng(0, 179.999))!, 222.6),
      1,
    );
  });

  test('a place on raised ground stands on it', () {
    final rgba = Uint8List(64 * 64 * 4);
    for (var i = 0; i < 64 * 64; i++) {
      rgba
        ..[i * 4] = 0x80 + 1
        ..[i * 4 + 3] = 255;
    }
    final heights = DemTiles()
      ..add(const TileId(0, 0, 0), DemTile.decode(rgba, 64, terrarium: true));
    final view = _view();
    final frame = _frame(view, terrain: Terrain(heights, 1, 0, 200));
    expect(frame.groundAt(near), closeTo(56, 1e-6));
    _expectNear(
      _onScreen(view, frame.matrixAt(near, height: 10)!),
      _projected(view, near, 66),
      0.02,
    );
  });
}
