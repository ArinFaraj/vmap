@TestOn('vm')
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/net/net.dart';
import 'package:vmap/src/options.dart';
import 'package:vmap/src/style/style_model.dart';
import 'package:vmap/src/tiles/tile_id.dart';
import 'package:vmap/src/tiles/worker.dart';

import 'support/mvt_fixture.dart' as mvt;

/// An archive of one tile, 0/0/0, that says it goes down to [maxZoom].
Uint8List _archive(int maxZoom) {
  final tile = mvt.tile('road', [
    (
      mvt.line,
      const {},
      [
        [0, 0, 4096, 4096],
      ],
    ),
  ]);
  // One entry: tile 0, a run of 1, its length, and offset 0 plus one.
  final root = [
    1,
    0,
    1,
    ...tile.length < 128
        ? [tile.length]
        : [tile.length & 127 | 128, tile.length >> 7],
    1,
  ];
  final header = ByteData(127);
  'PMTiles'.codeUnits.asMap().forEach(header.setUint8);
  header
    ..setUint8(7, 3)
    ..setUint64(8, 127, Endian.little)
    ..setUint64(16, root.length, Endian.little)
    ..setUint64(56, 127 + root.length, Endian.little)
    ..setUint8(97, 1)
    ..setUint8(98, 1)
    ..setUint8(99, 1)
    ..setUint8(101, maxZoom);
  return Uint8List.fromList([...header.buffer.asUint8List(), ...root, ...tile]);
}

Future<void> _until(bool Function() done) async {
  final watch = Stopwatch()..start();
  while (!done()) {
    if (watch.elapsed > const Duration(seconds: 5)) fail('timed out');
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}

void main() {
  setUp(() => HttpOverrides.global = null);

  test('an archive kept for offline use shows without the network', () async {
    var deepest = 0;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    var down = false;
    server.listen((request) {
      if (down) {
        request.response.statusCode = 503;
      } else {
        request.response.add(_archive(deepest));
      }
      request.response.close();
    });
    final cache = await Directory.systemTemp.createTemp('vmap-archive');
    addTearDown(() => cache.delete(recursive: true));

    final style = <String, Object?>{
      'version': 8,
      'sources': {
        'roads': {
          'type': 'vector',
          'url': 'pmtiles://http://127.0.0.1:${server.port}/a.pmtiles',
        },
      },
      'layers': [
        {
          'id': 'road',
          'type': 'line',
          'source': 'roads',
          'source-layer': 'road',
        },
      ],
    };
    final loaded = <TileId>[];
    final failed = <Object>[];
    TilePool open() {
      final pool = TilePool(
        VmapNetworkOptions(cacheDirectory: cache.path, workers: 1),
        style: style,
        nameKeys: null,
        sheet: StyleSheet.compile(style),
        source: 0,
        onLoaded: (id, _) => loaded.add(id),
        onFailed: (_, failure) => failed.add(failure),
        onStartFailed: failed.add,
        shared: SharedFetches().fetch,
      );
      addTearDown(pool.close);
      return pool;
    }

    final online = open();
    expect(await online.keep(const TileId(0, 0, 0)), isTrue);
    expect(online.maxZoom, 0);
    online.close();

    down = true;
    final offline = open();
    await _until(() => offline.workerCount > 0);
    expect(offline.startError, isNull);
    expect(offline.maxZoom, 0);
    // Past the archive's deepest zoom, so drawn from the tile on disk.
    offline.want(const [TileId(2, 1, 1)]);
    await _until(() => loaded.isNotEmpty);
    // That the archive could not be asked again is still told.
    await _until(() => failed.isNotEmpty);
    expect(failed.single, isA<HttpFailure>());
    offline.close();

    down = false;
    deepest = 3;
    final deeper = open();
    await _until(() => deeper.maxZoom == 3);
    // And it is what the next start without the network goes by.
    await _until(
      () => cache.listSync().whereType<File>().any(
        (file) => file.path.endsWith('.txt') && file.readAsStringSync() == '3',
      ),
    );
  });
}
