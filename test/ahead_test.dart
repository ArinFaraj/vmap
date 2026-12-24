@TestOn('vm')
library;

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
    server.listen((request) {
      asked.add(request.uri.path);
      final response = request.response;
      if (request.uri.path == '/style') {
        response.write(jsonEncode(style));
      } else if (request.uri.path == '/hills') {
        response.write(jsonEncode(hilly));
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
