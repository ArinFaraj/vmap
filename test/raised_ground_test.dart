import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/camera/view.dart';
import 'package:vmap/src/options.dart';
import 'package:vmap/src/style/style_model.dart';
import 'package:vmap/src/terrain/raised_ground.dart';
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

  test('a map not shown yet stands at its height at once', () {
    final hills = ground();
    final (view: raised, :easing) = hills.raise(view, ease: false);
    expect(easing, isFalse);
    final again = hills.raise(view, ease: false).view;
    expect(raised.eye.x, again.eye.x);
    expect(raised.eye.y, again.eye.y);
  });
}
