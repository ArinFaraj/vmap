@TestOn('vm')
library;

import 'dart:io';
import 'dart:isolate';

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/net/net.dart';
import 'package:vmap/src/options.dart';
import 'package:vmap/src/style/style_model.dart';
import 'package:vmap/src/tiles/protocol.dart';
import 'package:vmap/src/tiles/tile_id.dart';
import 'package:vmap/src/tiles/tile_workers.dart';
import 'package:vmap/src/tiles/worker.dart';

Map<String, Object?> _points(int count) => {
  'type': 'FeatureCollection',
  'features': [
    for (var i = 0; i < count; i++)
      {
        'type': 'Feature',
        'properties': const <String, Object?>{},
        'geometry': {
          'type': 'Point',
          'coordinates': [i * 0.01, 0.1],
        },
      },
  ],
};

Map<String, Object?> _style(Map<String, Object?> data) => {
  'version': 8,
  'sources': {
    for (final e in data.entries) e.key: {'type': 'geojson', 'data': e.value},
  },
  'layers': [
    for (final name in data.keys)
      {'id': name, 'type': 'circle', 'source': name},
  ],
};

Future<void> _until(bool Function() done) async {
  final watch = Stopwatch()..start();
  while (!done()) {
    if (watch.elapsed > const Duration(seconds: 5)) fail('timed out');
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

void main() {
  setUp(() => HttpOverrides.global = null);

  TileWorkers workers(int count) {
    final made = TileWorkers(count, shared: SharedFetches().fetch);
    addTearDown(made.close);
    return made;
  }

  TilePool pool(
    TileWorkers workers,
    Map<String, Object?> style,
    int source,
    Map<int, int> dots, [
    void Function(Object error)? onStartFailed,
  ]) {
    final sheet = StyleSheet.compile(style);
    final made = TilePool(
      const VmapNetworkOptions(),
      style: style,
      nameKeys: null,
      sheet: sheet,
      source: source,
      workers: workers,
      onLoaded: (id, tile) => dots[source] = tile.meshes.fold<int>(
        0,
        (sum, m) => sum + m.chunk.indices.length,
      ),
      onFailed: (id, failure) => fail('$failure'),
      onStartFailed: onStartFailed,
      rest: (_) => const Duration(milliseconds: 50),
    );
    addTearDown(made.close);
    return made..want(const [TileId(0, 0, 0)]);
  }

  test('sources share the workers, each with its own data', () async {
    final shared = workers(2);
    final style = _style({'a': _points(1), 'b': _points(2), 'c': _points(3)});
    final dots = <int, int>{};
    final pools = [for (var i = 0; i < 3; i++) pool(shared, style, i, dots)];
    await _until(() => dots.length == 3);
    expect(shared.running, 2);
    expect(dots[1], 2 * dots[0]!);
    expect(dots[2], 3 * dots[0]!);

    for (final p in pools) {
      p.close();
    }
    expect(shared.running, 2, reason: 'they wait for the next source');
    dots.clear();
    pool(shared, _style({'a': _points(4)}), 0, dots);
    pool(shared, _style({'a': _points(4), 'b': _points(1)}), 1, dots);
    await _until(() => dots.length == 2);
    expect(dots[0], 4 * dots[1]!);
    expect(shared.running, 2);
  });

  test('a look is kept while only data changes', () {
    final shared = workers(1);
    final first = shared.lookOf(_style({'a': _points(1)}));
    expect('${first.style}', isNot(contains('Point')));
    expect(shared.lookOf(_style({'a': _points(2)})), same(first));
    expect(
      shared.lookOf(_style({'a': _points(2)}), nameKeys: ['name:en']),
      isNot(same(first)),
    );
    expect(shared.lookOf(_style({'b': _points(2)})), isNot(same(first)));
  });

  test(
    'a source that closes has its tiles dropped, not the others\'',
    () async {
      final shared = workers(1);
      final style = _style({'a': _points(1), 'b': _points(2)});
      final dots = <int, int>{};
      final first = pool(shared, style, 0, dots);
      pool(shared, style, 1, dots);
      first.close();
      await _until(() => dots.isNotEmpty);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(dots.keys, [1]);
    },
  );

  test('the load of a worker is what all its sources wait for', () async {
    final shared = workers(1);
    const config = VmapNetworkOptions();
    final look = shared.lookOf(_style({'a': _points(1), 'b': _points(1)}));
    Future<TileSession> open(int source) => shared.open(
      WorkerSetup(
        template: 'geojson',
        config: config,
        look: look,
        source: source,
        data: _points(1),
      ),
      (_, _) {},
    );
    final [a, b] = await Future.wait([open(0), open(1)]);
    a.busy = 2;
    b.busy = 3;
    expect((a.load, b.load), (5, 5));
    a.close();
    expect(b.load, 3);
  });

  WorkerSetup setup(TileLook look, int source, Object? data) => WorkerSetup(
    template: 'geojson',
    config: const VmapNetworkOptions(),
    look: look,
    source: source,
    data: data,
  );

  test('data that cannot be read is told, and stops no other source', () async {
    final shared = workers(1);
    final bad = _points(2);
    ((bad['features']! as List).first as Map)['geometry'] = {
      'type': 'Point',
      'coordinates': [double.nan, 0.1],
    };
    final style = _style({'a': _points(1), 'b': bad});
    ((style['sources']! as Map)['b'] as Map)['cluster'] = true;
    final dots = <int, int>{};
    final told = <Object>[];
    pool(shared, style, 0, dots);
    pool(shared, style, 1, {}, told.add);
    await _until(() => told.isNotEmpty);
    dots.clear();
    pool(shared, style, 0, dots);
    await _until(() => dots.isNotEmpty);
    expect(told, hasLength(1));
  });

  test('a worker that dies is told of and replaced', () async {
    final shared = workers(1);
    final style = _style({'a': _points(1)});
    final dots = <int, int>{};
    final told = <Object>[];
    final first = pool(shared, style, 0, dots, told.add);
    await _until(() => dots.isNotEmpty);
    expect(told, isEmpty);
    dots.clear();
    // The style has no such source.
    await shared.open(setup(shared.lookOf(style), 9, null), (_, _) {});
    await _until(() => told.isNotEmpty);
    expect('${told.single}', contains('died'));
    first.want(const [TileId(0, 0, 0)]);
    await _until(() => dots.isNotEmpty);
    expect(shared.running, 1);
  });

  test('a style that could not be sent is sent with the next source', () async {
    final shared = workers(1);
    pool(shared, _style({'a': _points(1)}), 0, {});
    final style = _style({'a': _points(1), 'b': _points(2)});
    final receive = ReceivePort();
    addTearDown(receive.close);
    await expectLater(
      shared.open(setup(shared.lookOf(style), 1, receive), (_, _) {}),
      throwsArgumentError,
    );
    final dots = <int, int>{};
    pool(shared, style, 1, dots);
    await _until(() => dots.isNotEmpty);
  });
}
