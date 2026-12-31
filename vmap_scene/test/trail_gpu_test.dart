@Tags(['gpu'])
library;

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/camera/mercator.dart';
import 'package:vmap/src/gpu/gpu_shim/gpu.dart' as gpu;
import 'package:vmap_scene/vmap_scene.dart';

import 'support/scene.dart';

const _green = ui.Color(0xFF20E800);

/// Four numbers a point, from places of 4096 across the scene's tile, how
/// opaque and how wide it is there.
Float64List _through(List<(double x, double y, double, double)> points) =>
    Float64List.fromList([
      for (final (x, y, opaque, metres) in points) ...[
        worldX(placeAt(x, y).longitude),
        worldY(placeAt(x, y).latitude),
        opaque,
        metres,
      ],
    ]);

final Object _skip = () {
  try {
    gpu.gpuContext;
    return false;
  } catch (_) {
    return 'Flutter GPU is off here.';
  }
}();

void main() {
  const open = [0, 0, 1, 0, 1, 1];
  setUpAll(() async {
    if (_skip == false) await Scene.setUp();
  });

  VmapTrailLayer layerOf(List<Float64List> trails) => VmapTrailLayer(
    trailsIn: (_, into) {
      for (final trail in trails) {
        into.add(trail, trail.length ~/ 4, _green);
      }
    },
  );

  /// How green the picture is at a point, over what is there without a trail.
  Future<int Function(int x, int y)> paint(
    Scene scene,
    List<Float64List> trails,
    String name,
  ) async {
    addTearDown(scene.dispose);
    final empty = await scene.paint([layerOf(const [])]);
    final pixels = await scene.paint([layerOf(trails)], save: name);
    expect(scene.errors, isEmpty);
    return (x, y) {
      final at = (y * scene.width + x) * 4;
      // Its red goes as the trail comes.
      return empty.getUint8(at) - pixels.getUint8(at);
    };
  }

  test(
    'a trail is as wide as asked, sharp, and fades along its way',
    skip: _skip,
    () async {
      final scene = Scene(pitch: 0, zoom: 19, block: open);
      // East over the middle, 600 of 4096 of the tile long.
      final green = await paint(scene, [
        _through([(1748, 2048, 0, 6), (2348, 2048, 1, 6)]),
      ], 'trail');
      final whole = green(330, 150);
      expect(whole, greaterThan(100));
      final fading = [for (var x = 80; x < 330; x += 50) green(x, 150)];
      expect(fading, [...fading]..sort());
      expect(fading.first, lessThan(whole * 0.5));
      // Across it: whole up to its edge, and then nothing.
      final across = [for (var y = 100; y < 200; y++) green(330, y)];
      final wide = across.where((value) => value > whole * 0.9).length;
      final soft = across.where((v) => v > 5 && v <= whole * 0.9).length;
      expect(wide, greaterThan(20));
      expect(soft, lessThan(5));
    },
  );

  test('no smooth edges are asked for without a trail', skip: _skip, () async {
    final scene = Scene(pitch: 0, zoom: 19, block: open);
    addTearDown(scene.dispose);
    final trails = <Float64List>[];
    final layer = layerOf(trails);
    await scene.paint([layer]);
    expect(layer.isWarm, isTrue);
    expect(layer.needsSamples, isFalse);
    trails.add(_through([(1748, 2048, 1, 6), (2348, 2048, 1, 6)]));
    await scene.paint([layer]);
    expect(layer.needsSamples, isTrue);
  });

  test('one trail is not joined to the next', skip: _skip, () async {
    final scene = Scene(pitch: 0, zoom: 19, block: open);
    final green = await paint(scene, [
      _through([(1748, 1948, 1, 4), (2348, 1948, 1, 4)]),
      _through([(1748, 2148, 1, 4), (2348, 2148, 1, 4)]),
    ], 'trails');
    final column = [for (var y = 0; y < 300; y++) green(200, y) > 50];
    var bands = 0;
    for (var y = 1; y < 300; y++) {
      if (column[y] && !column[y - 1]) bands++;
    }
    expect(bands, 2);
    expect(green(200, 150), 0);
  });

  test('a house stands before a trail', skip: _skip, () async {
    final trail = _through([(1748, 1990, 1, 3), (2348, 1990, 1, 3)]);
    int seen(int Function(int, int) green) {
      var count = 0;
      for (var y = 0; y < 300; y++) {
        for (var x = 150; x < 250; x++) {
          if (green(x, y) > 50) count++;
        }
      }
      return count;
    }

    final free = seen(await paint(Scene(block: open), [trail], 'trail-free'));
    expect(free, greaterThan(100));
    expect(
      seen(await paint(Scene(), [trail], 'trail-behind')),
      lessThan(free * 0.3),
    );
  });
}
