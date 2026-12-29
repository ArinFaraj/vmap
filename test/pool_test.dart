@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/net/net.dart';
import 'package:vmap/src/style/style_model.dart';
import 'package:vmap/src/options.dart';
import 'package:vmap/src/tiles/tile_id.dart';
import 'package:vmap/src/tiles/worker.dart';

Future<HttpServer> _serve(void Function(HttpRequest request) answer) async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  server.listen(answer);
  addTearDown(() => server.close(force: true));
  return server;
}

Future<void> _until(bool Function() done) async {
  final watch = Stopwatch()..start();
  while (!done()) {
    if (watch.elapsed > const Duration(seconds: 5)) fail('timed out');
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}

/// A pool of one source whose TileJSON and tiles [server] answers, with
/// tiles down to zoom 3.
TilePool _poolOf(
  HttpServer server, {
  void Function(TileId id)? loaded,
  void Function(TileId id)? failed,
  Duration Function(int failures) rest = restAfter,
  Map<String, Object?> given = const {},
}) {
  final style = <String, Object?>{
    'version': 8,
    'sources': {
      'roads': {
        'type': 'vector',
        'url': 'http://127.0.0.1:${server.port}/tiles.json',
        ...given,
      },
    },
    'layers': [
      {'id': 'road', 'type': 'line', 'source': 'roads', 'source-layer': 'road'},
    ],
  };
  final pool = TilePool(
    const VmapNetworkOptions(workers: 2),
    style: style,
    nameKeys: null,
    sheet: StyleSheet.compile(style),
    source: 0,
    onLoaded: (id, _) => loaded?.call(id),
    shared: SharedFetches().fetch,
    onFailed: (id, _) => failed?.call(id),
    rest: rest,
  );
  addTearDown(pool.close);
  return pool;
}

void _answerTileJson(HttpRequest request, int port) => request.response
  ..write('{"tiles":["http://127.0.0.1:$port/{z}/{x}/{y}"],"maxzoom":3}')
  ..close();

void main() {
  setUp(() => HttpOverrides.global = null);

  test('a non-success TileJSON response cannot initialize a source', () async {
    late final HttpServer server;
    server = await _serve((request) {
      request.response.statusCode = HttpStatus.serviceUnavailable;
      _answerTileJson(request, server.port);
    });
    final pool = _poolOf(server);

    await expectLater(
      pool.keep(const TileId(0, 0, 0)),
      throwsA(
        isA<HttpFailure>().having(
          (error) => error.status,
          'status',
          HttpStatus.serviceUnavailable,
        ),
      ),
    );
  });

  test('the pieces cut from one deepest tile share its download', () async {
    final asked = <String>[];
    late final HttpServer server;
    server = await _serve((request) async {
      if (request.uri.path == '/tiles.json') {
        return _answerTileJson(request, server.port);
      }
      asked.add(request.uri.path);
      await Future<void>.delayed(const Duration(milliseconds: 200));
      await request.response.close();
    });
    final loaded = <TileId>{};
    final pool = _poolOf(server, loaded: loaded.add);
    final pieces = [
      for (var y = 0; y < 4; y++)
        for (var x = 0; x < 4; x++) TileId(5, 8 + x, 8 + y),
    ];
    pool.want(pieces);
    await _until(() => pool.maxZoom == 3);
    pool.want(pieces);
    await _until(() => loaded.length == pieces.length);
    expect(asked, ['/3/2/2']);
  });

  test('a tile the camera has left is called off, and is no failure', () async {
    late final HttpServer server;
    server = await _serve((request) {
      if (request.uri.path == '/tiles.json') {
        _answerTileJson(request, server.port);
      }
    });
    final failed = <TileId>[];
    final pool = _poolOf(server, failed: failed.add);
    const left = TileId(3, 0, 0), now = TileId(3, 7, 7);
    pool.want(const [left]);
    await _until(() => pool.isLoading(left));
    await _until(() {
      pool.want(const [now]);
      return !pool.isLoading(left);
    });
    expect(failed, isEmpty);
  });

  test(
    'tiles wanted for later leave half the places for those needed now',
    () async {
      late final HttpServer server;
      server = await _serve((request) {
        if (request.uri.path == '/tiles.json') {
          _answerTileJson(request, server.port);
        }
      });
      final pool = _poolOf(server);
      final later = [for (var x = 0; x < 8; x++) TileId(3, x, 0)];
      final now = [for (var x = 0; x < 6; x++) TileId(3, x, 4)];
      pool.want(const [], later: later);
      await _until(() => later.where(pool.isLoading).length == 6);
      await Future<void>.delayed(const Duration(milliseconds: 100));
      pool.want(now, later: later);
      expect(later.where(pool.isLoading), hasLength(6));
      await _until(() => now.every(pool.isLoading));
    },
  );

  test('on a slow network the first tiles share it with few others', () async {
    late final HttpServer server;
    server = await _serve((request) async {
      if (request.uri.path == '/tiles.json') {
        return _answerTileJson(request, server.port);
      }
      await Future<void>.delayed(const Duration(milliseconds: 500));
      await request.response.close();
    });
    final loaded = <TileId>{};
    final pool = _poolOf(server, loaded: loaded.add);
    const over = TileId(1, 1, 1);
    final sharp = [for (var x = 0; x < 6; x++) TileId(3, x, 4)];
    pool.want(const [TileId(0, 0, 0)]);
    await _until(() => loaded.isNotEmpty);
    expect(pool.latencyMs, greaterThan(400));

    pool.want(sharp, first: const [over]);
    expect(pool.isLoading(over), isTrue);
    expect(sharp.where(pool.isLoading), hasLength(2));
    await _until(() => loaded.contains(over));
    await _until(
      () => sharp.every((t) => pool.isLoading(t) || loaded.contains(t)),
    );
  });

  test(
    'a source that starts after failing no longer reports the failure',
    () async {
      var fail = true;
      final server = await _serve((request) {
        if (fail) {
          request.response.statusCode = 500;
        } else {
          request.response.write(
            '{"tiles":["http://127.0.0.1:1/{z}/{x}/{y}"],"maxzoom":3}',
          );
        }
        request.response.close();
      });
      final style = <String, Object?>{
        'version': 8,
        'sources': {
          'roads': {
            'type': 'vector',
            'url': 'http://127.0.0.1:${server.port}/tiles.json',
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
      final pool = TilePool(
        const VmapNetworkOptions(workers: 1),
        style: style,
        nameKeys: null,
        sheet: StyleSheet.compile(style),
        source: 0,
        onLoaded: (_, _) {},
        shared: SharedFetches().fetch,
        onFailed: (_, _) {},
        rest: (_) => const Duration(milliseconds: 100),
      );
      addTearDown(pool.close);
      await _until(() => pool.startError != null);

      fail = false;
      pool.want(const []);
      await _until(() => pool.maxZoom == 3);
      expect(pool.startError, isNull);
    },
  );

  test('a source that cannot start rests before it asks again', () async {
    var asked = 0;
    final server = await _serve((request) {
      asked++;
      request.response
        ..statusCode = 500
        ..close();
    });
    final pool = _poolOf(server, rest: (_) => const Duration(hours: 1));
    await _until(() => pool.startError != null);

    for (var frame = 0; frame < 20; frame++) {
      pool.want(const [TileId(1, 0, 0)]);
      await Future<void>.delayed(const Duration(milliseconds: 16));
    }
    expect(asked, 1);
    expect(pool.workerCount, 0);
  });

  test('a source closed while it rests does not start again', () async {
    var asked = 0;
    final server = await _serve((request) {
      asked++;
      request.response
        ..statusCode = 500
        ..close();
    });
    final pool = _poolOf(server, rest: (_) => const Duration(milliseconds: 50));
    await _until(() => pool.startError != null);
    pool.close();

    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(asked, 1);
  });

  test('a tile set the server replaced is deleted from the cache', () async {
    const before = 'http://127.0.0.1:1/old/{z}/{x}/{y}';
    final server = await _serve((request) {
      request.response
        ..write('{"tiles":["http://127.0.0.1:1/new/{z}/{x}/{y}"]}')
        ..close();
    });
    final address = 'http://127.0.0.1:${server.port}/tiles.json';
    final cache = await Directory.systemTemp.createTemp('vmap-pool');
    addTearDown(() => cache.delete(recursive: true));
    File('${cache.path}/source-${cacheKey(address)}.txt')
        .writeAsStringSync('$before\n14');
    final stale = Directory('${cache.path}/tiles-${cacheKey(before)}/1/0')
      ..createSync(recursive: true);
    final style = <String, Object?>{
      'version': 8,
      'sources': {
        'roads': {'type': 'vector', 'url': address},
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
    final pool = TilePool(
      VmapNetworkOptions(cacheDirectory: cache.path, workers: 1),
      style: style,
      nameKeys: null,
      sheet: StyleSheet.compile(style),
      source: 0,
      onLoaded: (_, _) {},
      shared: SharedFetches().fetch,
      onFailed: (_, _) {},
    );
    addTearDown(pool.close);
    await _until(() => !stale.parent.existsSync());
  });

  test('a TileJSON says which tiles there are and how rows count', () async {
    final asked = <String>[];
    late final HttpServer server;
    server = await _serve((request) {
      if (request.uri.path == '/tiles.json') {
        request.response
          ..write(
            '{"tiles":["http://127.0.0.1:${server.port}/{z}/{x}/{y}"],'
            '"minzoom":1,"maxzoom":3,"scheme":"tms","bounds":[-170,5,-5,80]}',
          )
          ..close();
        return;
      }
      asked.add(request.uri.path);
      request.response.close();
    });
    final loaded = <TileId>{};
    final pool = _poolOf(server, loaded: loaded.add);
    const wanted = [
      TileId(0, 0, 0),
      TileId(3, 1, 1),
      TileId(3, 6, 1),
      TileId(3, 1, 6),
    ];
    pool.want(wanted);
    await _until(() => loaded.length == wanted.length);
    expect(asked, ['/3/1/6']);
  });

  test('what a style says of its source wins over its TileJSON', () async {
    final asked = <String>[];
    late final HttpServer server;
    server = await _serve((request) {
      if (request.uri.path == '/tiles.json') {
        request.response
          ..write(
            '{"tiles":["http://127.0.0.1:${server.port}/{z}/{x}/{y}"],'
            '"minzoom":2,"maxzoom":14,"scheme":"tms"}',
          )
          ..close();
        return;
      }
      asked.add(request.uri.path);
      request.response.close();
    });
    final loaded = <TileId>{};
    final pool = _poolOf(
      server,
      loaded: loaded.add,
      given: const {'minzoom': 0, 'maxzoom': 3, 'scheme': 'xyz'},
    );
    pool.want(const [TileId(1, 0, 0), TileId(4, 2, 2)]);
    await _until(() => loaded.length == 2);
    expect(pool.maxZoom, 3);
    expect(asked, unorderedEquals(['/1/0/0', '/3/1/1']));
  });

  test('a cache name is the same in every run', () {
    expect(cacheKey(''), 'ztntfp');
    expect(cacheKey('https://tiles.example/{z}/{x}/{y}'), 'ihc08t');
  });
}
