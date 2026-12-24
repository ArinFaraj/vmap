@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/options.dart';
import 'package:vmap/src/tiles/ahead.dart';
import 'package:vmap/src/tiles/protocol.dart';
import 'package:vmap/src/tiles/tile_id.dart';

import 'support/mvt_fixture.dart';

void main() {
  late HttpServer server;
  late Map<String, Object?> style;
  final asked = <String>[];
  final answers = <WorkerReply>[];
  late AheadTiles ahead;

  setUp(() async {
    asked.clear();
    answers.clear();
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
    server.listen((request) {
      asked.add(request.uri.path);
      final response = request.response;
      if (request.uri.path == '/style') {
        response.write(jsonEncode(style));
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
}
