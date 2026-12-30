@TestOn('vm')
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/camera/mercator.dart';
import 'package:vmap/src/style/style_model.dart';
import 'package:vmap/src/tiles/built_tile.dart';
import 'package:vmap/src/net/net.dart';
import 'package:vmap/src/tiles/protocol.dart';
import 'package:vmap/src/tiles/tile_id.dart';
import 'package:vmap/src/tiles/tile_store.dart';
import 'package:vmap/src/tiles/tile_worker.dart';
import 'package:vmap/src/options.dart';
import 'package:vmap/src/tiles/worker.dart';

import 'support/files.dart';
import 'support/mvt_fixture.dart';

Map<String, Object?> _place(double lon, double lat, String name) => {
  'type': 'Feature',
  'properties': {'name': name},
  'geometry': {
    'type': 'Point',
    'coordinates': [lon, lat],
  },
};

Map<String, Object?> _style(Map<String, Object?> source, String layer) => {
  'version': 8,
  'sources': {'data': source},
  'layers': [
    {'id': 'dots', 'type': 'circle', 'source': 'data', 'source-layer': layer},
  ],
};

TilePool _pool(
  Map<String, Object?> style, {
  TileLoaded? onLoaded,
  TileFailed? onFailed,
  String? cacheDirectory,
  bool gpu = false,
}) {
  final pool = TilePool(
    VmapNetworkOptions(workers: 1, cacheDirectory: cacheDirectory),
    style: style,
    nameKeys: null,
    sheet: StyleSheet.compile(style),
    source: 0,
    onLoaded: onLoaded ?? (_, _) {},
    shared: SharedFetches().fetch,
    onFailed: onFailed ?? (_, _) {},
    gpu: gpu,
  );
  addTearDown(pool.close);
  return pool;
}

void main() {
  setUp(() => HttpOverrides.global = null);

  final clustered = _style({
    'type': 'geojson',
    'cluster': true,
    'clusterMaxZoom': 5,
    'data': {
      'type': 'FeatureCollection',
      'features': [
        _place(44.000, 36.000, 'a'),
        _place(44.001, 36.000, 'b'),
        _place(44.000, 36.001, 'c'),
        _place(10.000, 50.000, 'far'),
      ],
    },
  }, '');
  const z = 2;
  final n = 1 << z;
  final x = tileColumn(44, z), y = tileRow(36, z);
  final px = (worldX(44) * n - x) * tileExtent;
  final py = (worldY(36) * n - y) * tileExtent;

  test('a worker builds the tile it is asked for', () async {
    final built = Completer<(TileId, BuiltTile)>();
    final pool = _pool(
      clustered,
      onLoaded: (id, tile) => built.complete((id, tile)),
    );
    pool.want([TileId(z, x, y)]);
    final (id, tile) = await built.future.timeout(const Duration(seconds: 5));
    expect(id, TileId(z, x, y));
    expect(tile.meshes, isNotEmpty);
  });

  test('a pool for the GPU builds streams, and meshes once told to', () async {
    final built = StreamController<BuiltTile>();
    final tiles = StreamIterator(built.stream);
    addTearDown(tiles.cancel);
    final pool = _pool(
      clustered,
      gpu: true,
      onLoaded: (_, tile) => built.add(tile),
    )..want([TileId(z, x, y)]);
    expect(await tiles.moveNext(), isTrue);
    expect(tiles.current.gpu, isNotNull);
    expect(tiles.current.meshes, isEmpty);

    pool
      ..buildForCanvas()
      ..want([TileId(z, x, y)]);
    expect(await tiles.moveNext(), isTrue);
    expect(tiles.current.gpu, isNull);
    expect(tiles.current.meshes, isNotEmpty);
  }, timeout: const Timeout(Duration(seconds: 10)));

  test('a lookup finds what is drawn at a point and in a box', () async {
    final pool = _pool(clustered);
    final near = await pool.query(TileId(z, x, y), px, py, 64, z.toDouble());
    expect(near, hasLength(1));
    expect(near.single.layers, ['dots']);
    expect(near.single.properties['point_count'], 3);

    final boxed = await pool.query(
      TileId(z, x, y),
      px,
      py,
      0,
      z.toDouble(),
      box: (64, 64),
    );
    expect(boxed, hasLength(1));
    final away = await pool.query(TileId(z, x, y), 10, 10, 4, z.toDouble());
    expect(away, isEmpty);
  });

  test('a cluster answers its zoom, its children and its points', () async {
    final pool = _pool(clustered);
    final hit = (await pool.query(
      TileId(z, x, y),
      px,
      py,
      64,
      z.toDouble(),
    )).single;
    final id = hit.properties['cluster_id']! as int;

    expect(await pool.clusterZoom(id), isNotNull);
    expect(await pool.clusterMembers(ClusterQuestion.children, id), isNotEmpty);
    final leaves = await pool.clusterMembers(
      ClusterQuestion.leaves,
      id,
      limit: 10,
    );
    final names = [for (final leaf in leaves) leaf.properties['name']]..sort();
    expect(names, ['a', 'b', 'c']);
    expect(
      await pool.clusterMembers(ClusterQuestion.leaves, id, limit: 2),
      hasLength(2),
    );
  });

  test('a cluster that does not exist answers nothing', () async {
    final pool = _pool(clustered);
    expect(await pool.clusterZoom(999999), isNull);
    expect(
      await pool.clusterMembers(ClusterQuestion.leaves, 999999, limit: 10),
      isEmpty,
    );
  });

  test('a tile from the network is built, and a refused one is told', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((request) {
      if (request.uri.path == '/1/0/0') {
        request.response.add(
          tile('roads', [
            (
              point,
              {'name': 'here'},
              [
                [100, 100],
              ],
            ),
          ]),
        );
      } else {
        request.response.statusCode = 500;
      }
      request.response.close();
    });
    final loaded = <TileId>[];
    final failed = <TileId>[];
    final pool = _pool(
      _style({
        'type': 'vector',
        'tiles': ['http://127.0.0.1:${server.port}/{z}/{x}/{y}'],
      }, 'roads'),
      onLoaded: (id, _) => loaded.add(id),
      onFailed: (id, _) => failed.add(id),
    );
    pool.want(const [TileId(1, 0, 0), TileId(1, 1, 0)]);
    final watch = Stopwatch()..start();
    while (loaded.isEmpty || failed.isEmpty) {
      if (watch.elapsed > const Duration(seconds: 5)) fail('timed out');
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    expect(loaded, [const TileId(1, 0, 0)]);
    expect(failed, [const TileId(1, 1, 0)]);
  });

  test('a tile asked for as its download is called off comes', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((request) => request.response.close());
    final style = _style({
      'type': 'vector',
      'tiles': ['http://127.0.0.1:${server.port}/{z}/{x}/{y}'],
    }, 'roads');
    final inbox = StreamController<Object?>();
    final replies = <int, WorkerReply>{};
    unawaited(
      tileWorkerMain(
        WorkerSetup(
          template: '',
          config: const VmapNetworkOptions(),
          look: TileLook(style: style),
          source: 0,
        ).toWire(),
        (message) {
          final reply = WorkerReply.fromWire(message! as List<Object?>);
          replies[reply.job] = reply;
        },
        inbox.stream,
      ),
    );
    addTearDown(inbox.close);
    for (final request in [
      const BuildTile(1, TileId(5, 8, 8), maxZoom: 3),
      const CancelTile(1),
      const BuildTile(2, TileId(5, 9, 8), maxZoom: 3),
      UseTemplate('http://127.0.0.1:${server.port}/{z}/{x}/{y}'),
    ]) {
      inbox.add(request.toWire());
    }
    final watch = Stopwatch()..start();
    while (replies.length < 2) {
      if (watch.elapsed > const Duration(seconds: 5)) fail('timed out');
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    expect(replies[1], isA<TileNotBuilt>());
    expect(replies[2], isA<TileBuilt>());
  });

  test('a tile whose glyphs are late says its names follow', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    final glyphs = Completer<void>();
    server.listen((request) async {
      await glyphs.future;
      request.response.statusCode = HttpStatus.notFound;
      await request.response.close();
    });
    final style = {
      'version': 8,
      'glyphs': 'http://127.0.0.1:${server.port}/{fontstack}/{range}.pbf',
      'sources': {
        'data': {
          'type': 'geojson',
          'data': {
            'type': 'Feature',
            'properties': {'name': 'Road'},
            'geometry': {
              'type': 'LineString',
              'coordinates': [
                [-120.0, 0.0],
                [120.0, 0.0],
              ],
            },
          },
        },
      },
      'layers': [
        {
          'id': 'names',
          'type': 'symbol',
          'source': 'data',
          'layout': {
            'text-field': '{name}',
            'text-font': ['Sans'],
            'symbol-placement': 'line',
          },
        },
      ],
    };
    final events = <String>[];
    final pool = TilePool(
      const VmapNetworkOptions(workers: 1),
      style: style,
      nameKeys: null,
      sheet: StyleSheet.compile(style),
      source: 0,
      onLoaded: (_, built) =>
          events.add('loaded ${built.labels.length} ${built.labelsFollow}'),
      onRelabeled: (_, built) => events.add('names ${built.labels.isNotEmpty}'),
      shared: SharedFetches().fetch,
      onFailed: (_, failure) => events.add('failed'),
      gpu: false,
    );
    addTearDown(pool.close);
    pool.want(const [TileId(0, 0, 0)]);
    final watch = Stopwatch()..start();
    while (events.length < 2) {
      if (watch.elapsed > const Duration(seconds: 5)) {
        fail('timed out: $events');
      }
      if (events.isNotEmpty && !glyphs.isCompleted) glyphs.complete();
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    expect(events, ['loaded 0 true', 'names true']);
  });

  group('a tile that cannot be read', () {
    late HttpServer server;
    late Directory cache;
    late String template;
    var asked = 0;
    const page = '<!DOCTYPE html><html><body>Sign in to this network</body>';

    setUp(() async {
      asked = 0;
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      cache = Directory.systemTemp.createTempSync('vmap_worker_test');
      template = 'http://127.0.0.1:${server.port}/{z}/{x}/{y}';
      addTearDown(() => server.close(force: true));
      addTearDown(() => cache.deleteSync(recursive: true));
    });

    File kept(int z, int x, int y) =>
        File('${cache.path}/${TileStore.vectorFolder(template)}/$z/$x/$y.pbf');

    Future<(List<TileId>, List<TileId>)> load(TileId id) async {
      final loaded = <TileId>[], failed = <TileId>[];
      final pool = _pool(
        _style({
          'type': 'vector',
          'tiles': [template],
        }, 'roads'),
        onLoaded: (id, _) => loaded.add(id),
        onFailed: (id, _) => failed.add(id),
        cacheDirectory: cache.path,
      );
      pool.want([id]);
      final watch = Stopwatch()..start();
      while (loaded.isEmpty && failed.isEmpty) {
        if (watch.elapsed > const Duration(seconds: 5)) fail('timed out');
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      await Future<void>.delayed(const Duration(milliseconds: 100));
      return (loaded, failed);
    }

    test('on disk is fetched again and replaced', () async {
      final good = tile('roads', [
        (
          point,
          {'name': 'here'},
          [
            [100, 100],
          ],
        ),
      ]);
      server.listen((request) {
        asked++;
        request.response
          ..add(good)
          ..close();
      });
      kept(1, 0, 0)
        ..createSync(recursive: true)
        ..writeAsStringSync(page);

      final (loaded, failed) = await load(const TileId(1, 0, 0));
      expect(failed, isEmpty);
      expect(loaded, [const TileId(1, 0, 0)]);
      expect(asked, 1);
      await holds(kept(1, 0, 0), good);
    });

    test('from the server is not kept', () async {
      server.listen((request) {
        asked++;
        request.response
          ..write(page)
          ..close();
      });

      final (loaded, failed) = await load(const TileId(1, 0, 0));
      expect(loaded, isEmpty);
      expect(failed, [const TileId(1, 0, 0)]);
      expect(kept(1, 0, 0).existsSync(), isFalse);
    });
  });
}
