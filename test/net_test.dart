@TestOn('vm')
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/engine.dart';
import 'package:vmap/src/errors.dart';
import 'package:vmap/src/net/net.dart';
import 'package:vmap/src/style/style.dart';
import 'package:vmap/src/style/style_model.dart' show TileCover;
import 'package:vmap/src/options.dart';
import 'package:vmap/src/platform/io.dart';

Future<HttpServer> serve(void Function(HttpRequest request) answer) async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  server.listen(answer);
  addTearDown(() => server.close(force: true));
  return server;
}

void main() {
  setUp(() => HttpOverrides.global = null);

  test('a source keeps every address it lists and spells out {s}', () {
    expect(tileTemplate(null), isNull);
    expect(tileTemplate(const <Object>[]), isNull);
    expect(
      tileTemplate(const ['https://one/{z}/{x}/{y}']),
      'https://one/{z}/{x}/{y}',
    );
    expect(tileTemplate(const ['https://{s}.tiles/{z}/{x}/{y}'])!.split(' '), [
      'https://a.tiles/{z}/{x}/{y}',
      'https://b.tiles/{z}/{x}/{y}',
      'https://c.tiles/{z}/{x}/{y}',
    ]);
  });

  test('a TileJSON is read from a 200 answer that lists tiles', () async {
    final answers = <String, (int, String)>{
      '/ok': (
        200,
        '{"tiles":["https://t/{z}/{x}/{y}"],"maxzoom":11.0,'
            '"minzoom":2,"bounds":[1,2,3,4],"scheme":"tms",'
            '"attribution":"one\\ntwo"}',
      ),
      '/bare': (200, '{"tiles":["https://t/{z}/{x}/{y}"]}'),
      '/down': (503, '{"tiles":["https://t/{z}/{x}/{y}"]}'),
      '/list': (200, '[]'),
      '/empty': (200, '{"tiles":[]}'),
    };
    final server = await serve((request) {
      final (status, body) = answers[request.uri.path]!;
      request.response
        ..statusCode = status
        ..write(body)
        ..close();
    });
    final client = Net(userAgent: 'test');
    addTearDown(client.close);
    Future<TileJson> read(String path) =>
        readTileJson(client, 'http://127.0.0.1:${server.port}$path', {});

    final ok = await read('/ok');
    expect(ok.template, 'https://t/{z}/{x}/{y}');
    expect((ok.maxZoom, ok.attribution), (11, 'one two'));
    expect(ok.cover.signature, '2|1.0,2.0,3.0,4.0|true');
    final bare = await read('/bare');
    expect((bare.maxZoom, bare.attribution), (null, null));
    expect(bare.cover.signature, const TileCover().signature);
    await expectLater(
      read('/down'),
      throwsA(isA<HttpFailure>().having((e) => e.status, 'status', 503)),
    );
    await expectLater(read('/list'), throwsFormatException);
    await expectLater(read('/empty'), throwsFormatException);
  });

  test('a retry rests by its failures in a row until it is stopped', () async {
    final rests = <int>[];
    final retry = RetryTimer(
      rest: (failures) {
        rests.add(failures);
        return Duration.zero;
      },
    );
    var ran = 0;
    retry.later(() => ran++);
    await Future<void>.delayed(Duration.zero);
    retry.later(() => ran++);
    await Future<void>.delayed(Duration.zero);
    retry
      ..later(() => ran++)
      ..stop()
      ..later(() => ran++);
    await Future<void>.delayed(const Duration(milliseconds: 10));

    expect(rests, [1, 2, 3]);
    expect(ran, 2);
  });

  test('what failed rests longer after each failure, up to a limit', () {
    expect(
      [for (var i = 1; i <= restLongestAfter + 2; i++) restAfter(i).inSeconds],
      [3, 6, 12, 24, 48, 96, 192, 384, 384, 384],
    );
  });

  test('tiles are spread over the addresses, each with the rest behind it', () {
    const template = 'https://a/{z}/{x}/{y} https://b/{z}/{x}/{y}';
    expect(tileUrls(template, 5, 2, 2), ['https://a/5/2/2', 'https://b/5/2/2']);
    expect(tileUrls(template, 5, 3, 2), ['https://b/5/3/2', 'https://a/5/3/2']);
    expect(tileUrls('https://a/{z}/{x}/{y}', 1, 0, 1), ['https://a/1/0/1']);
  });

  test('a tile comes from the next address when one fails', () async {
    final asked = <String>[];
    final bad = await serve((request) {
      asked.add('bad');
      request.response
        ..statusCode = 503
        ..close();
    });
    final good = await serve((request) {
      asked.add('good ${request.headers.value('x-key')}');
      request.response
        ..write('tile')
        ..close();
    });
    final client = Net();
    addTearDown(client.close);
    final template =
        'http://127.0.0.1:${bad.port}/{z}/{x}/{y} '
        'http://127.0.0.1:${good.port}/{z}/{x}/{y}';
    final (url, response) = await getTile(client, template, 3, 1, 1, const {
      'x-key': 'secret',
    });
    expect(response.status, 200);
    expect(utf8.decode(response.bytes), 'tile');
    expect(url, 'http://127.0.0.1:${good.port}/3/1/1');
    expect(asked, ['bad', 'good secret']);
  });

  test('the answer of the last address stands when all fail', () async {
    final bad = await serve((request) {
      request.response
        ..statusCode = 503
        ..close();
    });
    final client = Net();
    addTearDown(client.close);
    final (_, response) = await getTile(
      client,
      'http://127.0.0.1:${bad.port}/{z}/{x}/{y}',
      3,
      1,
      1,
      const {},
    );
    expect(response.status, 503);
  });

  test(
    'the style is asked for with the headers, and a failure is told',
    () async {
      var fail = true;
      final keys = <String?>[];
      final server = await serve((request) {
        keys.add(request.headers.value('authorization'));
        if (fail) {
          request.response.statusCode = 500;
        } else {
          request.response.write('{"version":8,"sources":{},"layers":[]}');
        }
        request.response.close();
      });
      final cache = await Directory.systemTemp.createTemp('vmap-net');
      addTearDown(() => cache.delete(recursive: true));
      final errors = <Object>[];
      final loaded = Completer<void>();
      final engine =
          VmapEngine(
              style: VmapStyle.url(
                'http://127.0.0.1:${server.port}/style.json',
              ),
              network: VmapNetworkOptions(
                cacheDirectory: cache.path,
                headers: const {'authorization': 'Bearer token'},
              ),
            )
            ..onError = (e) {
              if (e.kind != VmapErrorKind.style) return;
              errors.add(e);
              if (!loaded.isCompleted) loaded.complete();
            };
      addTearDown(engine.dispose);
      await loaded.future.timeout(const Duration(seconds: 5));
      expect(keys, ['Bearer token']);
      expect((errors.single as VmapError).cause, isA<HttpFailure>());
      expect(engine.error, isNotNull);

      fail = false;
      engine.reload();
      await _until(() => cache.listSync().isNotEmpty);
      expect(engine.error, isNull);

      File('${cache.path}/mine.txt').writeAsStringSync('keep');
      Directory('${cache.path}/raster-abc/1').createSync(recursive: true);
      Directory('${cache.path}/glyphs-abc/1').createSync(recursive: true);
      await engine.clearCache();
      final left = [
        for (final entry in cache.listSync())
          if (!entry.path.contains('style-')) entry.uri.pathSegments.last,
      ];
      expect(left, ['mine.txt']);
    },
  );

  test('clearing the cache goes past a folder it cannot delete', () async {
    final cache = await Directory.systemTemp.createTemp('vmap-net');
    final locked = Directory('${cache.path}/tiles-m')..createSync();
    addTearDown(() {
      _mode('755', locked);
      cache.deleteSync(recursive: true);
    });
    File('${locked.path}/tile').writeAsStringSync('kept');
    _mode('555', locked);
    try {
      File('${locked.path}/other').writeAsStringSync('');
      return markTestSkipped('root may delete it');
    } on FileSystemException {
      // As it should be.
    }
    final others = [
      for (final name in ['a', 'f', 'k', 'p', 'u', 'z'])
        Directory('${cache.path}/tiles-$name')..createSync(),
    ];

    await deleteCached(cache.path, (name) => name.startsWith('tiles-'));

    expect(locked.existsSync(), isTrue);
    expect([
      for (final folder in others)
        if (folder.existsSync()) folder.path,
    ], isEmpty);
  }, skip: Platform.isWindows ? 'no chmod' : null);
}

void _mode(String mode, Directory folder) =>
    Process.runSync('chmod', [mode, folder.path]);

Future<void> _until(bool Function() done) async {
  final watch = Stopwatch()..start();
  while (!done()) {
    if (watch.elapsed > const Duration(seconds: 5)) fail('timed out');
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}
