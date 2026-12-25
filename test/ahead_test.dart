@TestOn('vm')
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:vmap/src/camera/map_camera.dart';
import 'package:vmap/src/options.dart';
import 'package:vmap/src/tiles/ahead.dart';
import 'package:vmap/src/tiles/protocol.dart';
import 'package:vmap/src/tiles/tile_id.dart';

import 'support/mvt_fixture.dart';

void main() {
  late HttpServer server;
  late Map<String, Object?> style, named;
  final asked = <String>[];
  final answers = <WorkerReply>[];
  late AheadTiles ahead;

  /// Answers the paths it holds only once they complete.
  final held = <String, Completer<void>>{};
  final broken = <String>{};

  setUp(() async {
    asked.clear();
    answers.clear();
    held.clear();
    broken.clear();
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    final here = 'http://127.0.0.1:${server.port}';
    style = {
      'version': 8,
      'sources': {
        'data': {
          'type': 'vector',
          'tiles': ['$here/{z}/{x}/{y}'],
        },
      },
      'layers': [
        {
          'id': 'dots',
          'type': 'circle',
          'source': 'data',
          'source-layer': 'roads',
        },
      ],
    };
    final dot = tile('roads', [
      (
        point,
        {'name': 'here'},
        [
          [100, 100],
        ],
      ),
    ]);
    named = {
      ...style,
      'sources': {
        'data': {'type': 'vector', 'url': '$here/tiles.json'},
      },
    };
    final hilly = {
      ...style,
      'sources': {
        ...style['sources']! as Map<String, Object?>,
        'heights': {
          'type': 'raster-dem',
          'tiles': ['$here/heights/{z}/{x}/{y}'],
        },
      },
      'terrain': {'source': 'heights'},
    };
    server.listen((request) async {
      final path = request.uri.path;
      asked.add(path);
      final response = request.response;
      if (held[path] case final hold?) await hold.future;
      if (broken.remove(path)) response.statusCode = 500;
      if (path == '/style') {
        response.write(jsonEncode(style));
      } else if (path == '/hills') {
        response.write(jsonEncode(hilly));
      } else if (path == '/named') {
        response.write(jsonEncode(named));
      } else if (path == '/tiles.json') {
        response.write(
          jsonEncode({
            'tiles': ['$here/named/{z}/{x}/{y}'],
            'maxzoom': 14,
          }),
        );
      } else {
        response.add(dot);
      }
      response.close();
    });
    ahead = AheadTiles({
      'style': '$here/style',
      'index': 0,
      'of': 1,
      'lat': 0,
      'lng': 0,
      'zoom': 4,
      'bearing': 0,
      'pitch': 0,
      'width': 300,
      'height': 300,
    }, (m) => answers.add(WorkerReply.fromWire(m! as List<Object?>)));
  });

  List<Object?> setup(Map<String, Object?> style) => WorkerSetup(
    template: '',
    config: const VmapNetworkOptions(),
    style: style,
    nameKeys: null,
    zoomOffset: 0,
    source: 0,
    gpu: true,
  ).toWire();

  Future<void> until(bool Function() done) async {
    final watch = Stopwatch()..start();
    while (!done()) {
      if (watch.elapsed > const Duration(seconds: 5)) fail('timed out');
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
  }

  int fetches(TileId id) =>
      asked.where((path) => path == '/${id.z}/${id.x}/${id.y}').length;

  AheadTiles tilted(String style) => AheadTiles({
    'style': 'http://127.0.0.1:${server.port}/$style',
    'index': 0,
    'of': 1,
    'lat': 46,
    'lng': 7.7,
    'zoom': 12,
    'bearing': 0,
    'pitch': 65,
    'width': 1280,
    'height': 800,
  }, (_) {});

  void want(int job, TileId id, [TileParts parts = TileParts.whole]) =>
      ahead.ask(BuildTile(job, id, maxZoom: 14, parts: parts).toWire());

  test('a tile of the first view is built once, before it is asked', () async {
    await until(() => asked.length > 1);
    expect(await ahead.adopt(setup(style)), isTrue);
    const id = TileId(4, 8, 8);
    want(7, id);
    await until(() => answers.whereType<TileBuilt>().isNotEmpty);
    expect(answers.whereType<TileBuilt>().single.job, 7);
    expect(fetches(id), 1);
  });

  test('a tile of another view is built when it is asked', () async {
    expect(await ahead.adopt(setup(style)), isTrue);
    const id = TileId(9, 3, 3);
    want(3, id);
    await until(() => answers.whereType<TileBuilt>().isNotEmpty);
    expect(answers.whereType<TileBuilt>().single.job, 3);
    expect(fetches(id), 1);
  });

  test('a tile asked twice is built again', () async {
    expect(await ahead.adopt(setup(style)), isTrue);
    const id = TileId(4, 8, 8);
    want(1, id);
    await until(() => answers.whereType<TileBuilt>().length == 1);
    want(2, id);
    await until(() => answers.whereType<TileBuilt>().length == 2);
    expect(answers.whereType<TileBuilt>().last.job, 2);
  });

  test('a tile it built is still asked for its buildings alone', () async {
    expect(await ahead.adopt(setup(style)), isTrue);
    want(5, const TileId(4, 8, 8), TileParts.buildings);
    await until(() => answers.whereType<TileBuilt>().isNotEmpty);
    expect(answers.whereType<TileBuilt>().single.job, 5);
  });

  test('a map with another style does not take the tiles', () async {
    expect(
      await ahead.adopt(
        setup({
          ...style,
          'layers': [
            {'id': 'plain', 'type': 'background'},
          ],
        }),
      ),
      isFalse,
    );
    expect(answers, isEmpty);
  });

  /// The first view of the style at [path], as the page's script names it.
  AheadTiles first(String path) => AheadTiles({
    'style': 'http://127.0.0.1:${server.port}$path',
    'index': 0,
    'of': 1,
    'lat': 0,
    'lng': 0,
    'zoom': 4,
    'bearing': 0,
    'pitch': 0,
    'width': 300,
    'height': 300,
  }, (m) => answers.add(WorkerReply.fromWire(m! as List<Object?>)));

  void tellAddress() => ahead.ask(
    UseTemplate('http://127.0.0.1:${server.port}/named/{z}/{x}/{y}').toWire(),
  );

  const middle = TileId(4, 8, 8);
  const path = '/named/4/8/8';

  test('a map does not wait for a style that does not come', () async {
    held['/named'] = Completer();
    ahead = first('/named');
    final watch = Stopwatch()..start();
    expect(await ahead.adopt(setup(named)), isFalse);
    expect(watch.elapsed, lessThan(const Duration(seconds: 1)));
    held['/named']!.complete();
  });

  test(
    'the style and the TileJSON the page tells are not waited for',
    () async {
      held['/named'] = Completer();
      held['/tiles.json'] = Completer();
      final here = 'http://127.0.0.1:${server.port}';
      ahead = first('/named')..tell('$here/named', jsonEncode(named));
      await until(() => asked.contains('/tiles.json'));
      ahead.tell(
        '$here/tiles.json',
        jsonEncode({
          'tiles': ['$here/named/{z}/{x}/{y}'],
          'maxzoom': 14,
        }),
      );
      await until(() => asked.contains(path));
      held['/named']!.complete();
      held['/tiles.json']!.complete();
    },
  );

  test('a map with another style does not wait for the TileJSON', () async {
    held['/tiles.json'] = Completer();
    ahead = first('/named');
    await until(() => asked.contains('/tiles.json'));
    expect(await ahead.adopt(setup(style)), isFalse);
    held['/tiles.json']!.complete();
  });

  test('a map here before the TileJSON has its own tiles built', () async {
    held['/tiles.json'] = Completer();
    ahead = first('/named');
    await until(() => asked.contains('/tiles.json'));
    expect(await ahead.adopt(setup(named)), isTrue);
    want(4, middle);
    tellAddress();
    await until(() => answers.whereType<TileBuilt>().isNotEmpty);
    expect(answers.whereType<TileBuilt>().single.job, 4);
    held['/tiles.json']!.complete();
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(asked.where((p) => p.startsWith('/named/')), [path]);
  });

  test('the address told again does not call off tiles on their way', () async {
    held[path] = Completer();
    ahead = first('/named');
    await until(() => asked.contains(path));
    expect(await ahead.adopt(setup(named)), isTrue);
    tellAddress();
    want(6, middle);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    held[path]!.complete();
    await until(() => answers.whereType<TileOutcome>().isNotEmpty);
    expect(answers.whereType<TileOutcome>().single, isA<TileBuilt>());
    expect(asked.where((p) => p == path), hasLength(1));
  });

  test('a tile that failed before it was asked is tried again', () async {
    broken.add(path);
    ahead = first('/named');
    await until(() => asked.contains(path));
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(await ahead.adopt(setup(named)), isTrue);
    want(8, middle);
    await until(() => answers.whereType<TileOutcome>().isNotEmpty);
    expect(answers.whereType<TileOutcome>().single, isA<TileBuilt>());
  });

  test(
    'over hills the first view is what raised ground is drawn from',
    () async {
      final view = const VmapCamera(
        center: LatLng(46, 7.7),
        zoom: 12,
        pitch: 65,
      ).view(1280, 800);
      Set<String> cover({required bool hills}) => {
        for (final t in view.cover(
          maxZoom: 14,
          variableZoom: hills,
          beyond: hills ? view.height : 0,
        ))
          '/${t.z}/${t.x}/${t.y}',
      };
      Set<String> tiles() => {
        for (final path in asked)
          if (path.split('/') case ['', final z, _, _] when z != '4') path,
      };
      expect(cover(hills: true), isNot(cover(hills: false)));
      for (final hills in [false, true]) {
        asked.clear();
        tilted(hills ? 'hills' : 'style');
        final wanted = cover(hills: hills);
        await until(() => tiles().length >= wanted.length);
        expect(tiles(), wanted);
      }
    },
  );

  test('one worker builds all that is cut from one tile of data', () {
    for (final id in const [TileId(14, 9651, 6160), TileId(14, 9652, 6160)]) {
      final owner = aheadOwner(id, 14, 2);
      for (final deeper in const [1, 2]) {
        final n = 1 << deeper;
        expect(
          {
            for (var x = 0; x < n; x++)
              for (var y = 0; y < n; y++)
                aheadOwner(
                  TileId(14 + deeper, id.x * n + x, id.y * n + y),
                  14,
                  2,
                ),
          },
          {owner},
        );
      }
    }
    expect(
      aheadOwner(const TileId(14, 9651, 6160), 14, 2),
      isNot(aheadOwner(const TileId(14, 9652, 6160), 14, 2)),
    );
  });
}
