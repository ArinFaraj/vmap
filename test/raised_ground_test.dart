import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/camera/view.dart';
import 'package:vmap/src/options.dart';
import 'package:vmap/src/style/style_model.dart';
import 'package:vmap/src/terrain/raised_ground.dart';
import 'package:vmap/src/terrain/terrain.dart';
import 'package:vmap/src/tiles/tile_id.dart';

import 'dem_tile_test.dart' show flat;

void main() {
  final view = MapView(
    centerX: 0.5,
    centerY: 0.5,
    zoom: 3,
    width: 400,
    height: 400,
    pitch: 40,
  );

  RaisedGround ground() {
    final ground = RaisedGround(
      const VmapNetworkOptions(),
      onLoaded: () {},
      onError: (_) {},
    );
    addTearDown(ground.close);
    ground.use(
      StyleSheet.compile(const {
        'version': 8,
        'sources': {
          'heights': {
            'type': 'raster-dem',
            'tiles': ['http://127.0.0.1:9/{z}/{x}/{y}'],
            'encoding': 'terrarium',
            'maxzoom': 0,
          },
        },
        'terrain': {'source': 'heights'},
        'layers': <Object?>[],
      }).terrain,
    );
    ground.raise(view);
    ground.tiles!.heights.add(const TileId(0, 0, 0), flat(4, 1000));
    return ground;
  }

  test('a map already shown rises to its height over some frames', () {
    final hills = ground();
    expect(hills.raise(view).easing, isTrue);
    var frames = 1;
    while (hills.raise(view).easing) {
      expect(++frames, lessThan(100));
    }
    expect(frames, greaterThan(10));
  });

  test('finer heights come in faster on a map not whole yet', () {
    int frames({required bool opening}) {
      final hills = ground();
      while (hills.raise(view).easing) {}
      hills.tiles!.heights.add(const TileId(0, 0, 0), flat(4, 1500));
      var n = 0;
      while (hills.raise(view, opening: opening).easing) {
        n++;
      }
      return n;
    }

    final opening = frames(opening: true);
    expect(opening, greaterThan(8));
    expect(opening, lessThan(frames(opening: false) * 0.75));
  });

  test('a map not shown yet stands at its height at once', () {
    final hills = ground();
    final (view: raised, :easing) = hills.raise(view, ease: false);
    expect(easing, isFalse);
    final again = hills.raise(view, ease: false).view;
    expect(raised.eye.x, again.eye.x);
    expect(raised.eye.y, again.eye.y);
  });

  test('heights that arrive one by one move the map smoothly', () {
    final view = MapView(
      centerX: 0.52131,
      centerY: 0.35614,
      zoom: 12.6,
      width: 360,
      height: 800,
      pitch: 63,
      bearing: 222,
    );
    final ground = RaisedGround(
      const VmapNetworkOptions(),
      onLoaded: () {},
      onError: (_) {},
    );
    addTearDown(ground.close);
    ground.use(
      StyleSheet.compile(const {
        'version': 8,
        'sources': {
          'heights': {
            'type': 'raster-dem',
            'tiles': ['http://127.0.0.1:9/{z}/{x}/{y}'],
            'encoding': 'terrarium',
          },
        },
        'terrain': {'source': 'heights'},
        'layers': <Object?>[],
      }).terrain,
    );
    ground.raise(view);
    final heights = ground.tiles!.heights;
    // Coarser tiles know less of how high the ground is.
    void arrive(int z) {
      final n = 1 << z;
      final x = (view.centerX * n).floor(), y = (view.centerY * n).floor();
      for (var dy = -2; dy <= 2; dy++) {
        for (var dx = -2; dx <= 2; dx++) {
          heights.add(
            TileId(z, x + dx, y + dy),
            flat(8, 0, height: (i, j) => 1500.0 + z * 150 + 20 * (i + j)),
          );
        }
      }
    }

    final (x: middleX, y: middleY) = view.screenCenter;
    final places = [
      for (final dy in const [-250.0, -120.0, 120.0, 250.0])
        view.unproject(middleX, middleY + dy)!,
    ];
    double heightOn(MapView raised, double x, double y) {
      final lift = ground.terrain!.at(
        x / view.worldSize,
        y / view.worldSize,
        view.zoom.floor(),
      );
      raised.projectAt(x, y, lift * perMetreAt(view));
      return raised.outY;
    }

    List<double>? before;
    var steepest = 0.0, middle = 0.0;
    for (var frame = 0; frame < 240; frame++) {
      switch (frame) {
        case 5:
          arrive(7);
        case 20:
          arrive(8);
        case 60:
          arrive(10);
        case 64:
          arrive(12);
        case 150:
          arrive(13);
      }
      final raised = ground.raise(view).view;
      final now = [for (final p in places) heightOn(raised, p.x, p.y)];
      middle = math.max(
        middle,
        (heightOn(raised, view.center.x, view.center.y) - middleY).abs(),
      );
      if (before != null) {
        for (final (i, y) in now.indexed) {
          steepest = math.max(steepest, (y - before[i]).abs());
        }
      }
      before = now;
    }
    expect(middle, lessThan(1));
    expect(steepest, lessThan(8));
    expect(ground.raise(view).easing, isFalse);
  });
}
