// ignore_for_file: invalid_use_of_protected_member
@TestOn('vm')
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/net/net.dart';
import 'package:vmap/src/offline/region_record.dart';
import 'package:vmap/src/options.dart' show VmapConfigNetwork;
import 'package:vmap/src/platform/kept_files.dart';
import 'package:vmap/src/raster/raster.dart';
import 'package:vmap/src/style/raster_style.dart';
import 'package:vmap/src/style/style_model.dart';
import 'package:vmap/src/tiles/tile_id.dart';
import 'package:vmap/src/tiles/worker.dart';
import 'package:vmap/vmap.dart';

import 'support/region_server.dart';

const _erbil = VmapBounds(LatLng(36.1, 43.9), LatLng(36.3, 44.15));
const _beside = VmapBounds(LatLng(36.1, 44.0), LatLng(36.3, 60));

Future<Directory> _folder() async {
  final folder = await Directory.systemTemp.createTemp('vmap-offline');
  addTearDown(() => folder.delete(recursive: true));
  return folder;
}

Future<void> _until(bool Function() done, [String what = '']) async {
  final watch = Stopwatch()..start();
  while (!done()) {
    if (watch.elapsed > const Duration(seconds: 8)) fail('timed out $what');
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}

VmapRegion _region(
  RegionServer server,
  String name, {
  VmapBounds bounds = _erbil,
  double maxZoom = 8,
}) => VmapRegion(
  name: name,
  bounds: bounds,
  maxZoom: maxZoom,
  style: VmapStyle.url(server.style),
);

Set<String> _tilesIn(Directory folder) => {
  for (final f in folder.listSync(recursive: true).whereType<File>())
    if (f.path.contains('/tiles-')) f.path.substring(folder.path.length),
};

void main() {
  setUp(() => HttpOverrides.global = null);

  test('a region draws without its server, from a new start', () async {
    final server = await RegionServer.start();
    final folder = await _folder();
    final config = VmapConfig(cache: VmapCache(folder.path), workers: 1);
    final offline = VmapOffline(config);
    final region = _region(server, 'erbil');

    final counted = await offline.count(region);
    expect(server.tilesAsked, isEmpty);
    expect(await offline.regions(), isEmpty);

    final steps = await offline.download(region).toList();
    final last = steps.last;
    expect(last.failed, 0);
    expect(last.fraction, 1);
    expect(last.region!.complete, isTrue);
    expect(last.region!.tiles, counted);
    expect(server.tilesAsked.length, counted);
    expect(server.asked.where((p) => p.startsWith('/fonts/')).toSet(), {
      '/fonts/Some%20Regular/0-255.pbf',
      '/fonts/Some%20Regular/1536-1791.pbf',
      '/fonts/Some%20Regular/65024-65279.pbf',
    }, reason: 'Latin, Arabic and its joined forms');
    final [kept] = await offline.regions();
    expect(kept.name, 'erbil');
    expect(kept.bounds, _erbil);
    expect(kept.bytes, greaterThan(1000));

    await server.stop();
    final engine = VmapEngine(
      style: VmapStyle.url(server.style),
      network: config.network,
    );
    addTearDown(engine.dispose);
    final errors = <VmapError>[];
    engine.onError = errors.add;
    await _until(() => engine.styleLoaded, 'style');
    expect(
      errors.where((e) => e.kind == VmapErrorKind.style),
      isEmpty,
      reason: 'the region stands in for the server',
    );

    final sheet = StyleSheet.compile(server.document);
    final loaded = <TileId>[], failed = <Object>[], named = <TileId>{};
    final pool = TilePool(
      config.network,
      style: server.document,
      nameKeys: null,
      sheet: sheet,
      source: 0,
      onLoaded: (id, tile) {
        loaded.add(id);
        if (tile.labels.isNotEmpty) named.add(id);
      },
      onRelabeled: (id, tile) {
        if (tile.labels.isNotEmpty) named.add(id);
      },
      onFailed: (_, failure) => failed.add(failure),
      shared: SharedFetches(directory: folder.path).fetch,
    );
    addTearDown(pool.close);
    // The second is past the deepest zoom, cut from the tile above.
    pool.want([TileId(6, 39, 25), TileId(8, 158, 102)]);
    await _until(() => loaded.length == 2, 'tiles, $failed');
    await _until(() => named.length == 2, 'names');
    expect(pool.maxZoom, 6);
    expect(pool.attribution, 'Someone');

    for (final layer in [sheet.terrain!, ...sheet.rasters]) {
      final heights = RasterDrawing.of(
        layer,
        config: config.network,
        onLoaded: () {},
        onError: failed.add,
      ) as TileDrawing;
      addTearDown(heights.close);
      await _until(() => heights.tileStore != null, 'heights');
      expect(heights.deepestZoom, 5);
      final tile = await heights.tileStore!.read(5, 19, 12);
      expect(tile, isNotEmpty, reason: '${layer is TerrainLayer}');
    }
    expect(failed, isEmpty);
  });

  test('a new tile set at the server leaves the region in use', () async {
    final server = await RegionServer.start();
    final folder = await _folder();
    final config = VmapConfig(cache: VmapCache(folder.path), workers: 1);
    await VmapOffline(config).download(_region(server, 'erbil')).drain<void>();
    server
      ..version = 'v2'
      ..asked.clear();
    final loaded = <TileId>[];
    TilePool open() => TilePool(
      config.network,
      style: server.document,
      nameKeys: null,
      sheet: StyleSheet.compile(server.document),
      source: 0,
      onLoaded: (id, _) => loaded.add(id),
      onFailed: (_, failure) => fail('$failure'),
      shared: SharedFetches(directory: folder.path).fetch,
    )..want(const [TileId(6, 39, 25)]);
    final online = open();
    await _until(() => loaded.isNotEmpty);
    await _until(() => folder.listSync().any((f) => f.path.endsWith('.txt')));
    online.close();
    expect(server.tilesAsked, isEmpty);

    await server.stop();
    loaded.clear();
    final offline = open();
    await _until(() => loaded.isNotEmpty);
    offline.close();
  });

  test('deleting a region keeps what another needs', () async {
    final server = await RegionServer.start();
    final folder = await _folder();
    final offline = VmapOffline(VmapConfig(cache: VmapCache(folder.path)));
    await offline.download(_region(server, 'a')).drain<void>();
    final alone = _tilesIn(folder);
    server.asked.clear();
    final wide = _region(server, 'b', bounds: _beside);
    final b = (await offline.download(wide).last).region!;
    expect(
      server.tilesAsked.length,
      _tilesIn(folder).length - alone.length,
      reason: 'the tiles both need are here',
    );
    expect(b.complete, isTrue);

    await offline.delete('a');
    expect([for (final r in await offline.regions()) r.name], ['b']);
    final record = (await RegionRecords(folder.path).named('b'))!;
    final files = RegionFiles(folder.path);
    var kept = 0;
    for (final (:area, :tiles) in record.covers) {
      for (final source in tiles) {
        for (final (z, x, y) in source.over(area)) {
          final file = RegionFiles.tile(files.tiles(source.address), z, x, y);
          expect(File(file).existsSync(), isTrue, reason: '$z/$x/$y');
          kept++;
        }
      }
    }
    expect(_tilesIn(folder), hasLength(kept));

    await offline.delete('b');
    expect(await offline.regions(), isEmpty);
    expect(
      Directory('${folder.path}/offline').listSync(recursive: true),
      everyElement(isA<Directory>()),
    );
  });

  test('a download that stops goes on where it was', () async {
    final server = await RegionServer.start();
    final folder = await _folder();
    final offline = VmapOffline(VmapConfig(cache: VmapCache(folder.path)));
    server.delay = const Duration(milliseconds: 30);
    final wide = _region(server, 'a', bounds: _beside);
    final some = Completer<void>();
    final download = offline.download(wide).listen((p) {
      if (p.done > 5 && !some.isCompleted) some.complete();
    });
    await some.future;
    await expectLater(
      offline.download(wide),
      emitsError(isA<StateError>()),
      reason: 'one download of a region at a time',
    );
    await download.cancel();
    final before = _tilesIn(folder).length;
    expect(before, greaterThan(5));
    expect((await offline.regions()).single.complete, isFalse);

    server
      ..delay = Duration.zero
      ..asked.clear();
    final last = await offline.download(wide).last;
    expect(last.region!.complete, isTrue);
    expect(server.tilesAsked.length, last.region!.tiles - before);

    server.asked.clear();
    await offline.download(wide, refresh: true).drain<void>();
    expect(server.tilesAsked.length, last.region!.tiles);
  });

  test('a region asked for differently lets go of the rest', () async {
    final server = await RegionServer.start();
    final folder = await _folder();
    final offline = VmapOffline(VmapConfig(cache: VmapCache(folder.path)));
    await offline.download(_region(server, 'a', bounds: _beside)).drain<void>();
    final last = await offline.download(_region(server, 'a', maxZoom: 3)).last;
    expect(_tilesIn(folder), hasLength(last.region!.tiles));
    final record = (await RegionRecords(folder.path).named('a'))!;
    expect(record.before, isEmpty);
  });

  test('tiles that fail leave the region incomplete, not the app', () async {
    final server = await RegionServer.start();
    final folder = await _folder();
    final offline = VmapOffline(VmapConfig(cache: VmapCache(folder.path)));
    server.broken = (path) => path == '/v1/6/39/25';
    final last = await offline.download(_region(server, 'a')).last;
    expect(last.failed, 1);
    expect(last.region!.complete, isFalse);
    server.broken = (_) => false;
    final again = await offline.download(_region(server, 'a')).last;
    expect(again.region!.complete, isTrue);

    server.broken = (path) => path == '/style.json';
    await expectLater(
      VmapOffline(VmapConfig(cache: VmapCache((await _folder()).path)))
          .download(_region(server, 'b')),
      emitsError(
        isA<VmapError>().having((e) => e.kind, 'kind', VmapErrorKind.style),
      ),
    );
  });

  test('a region over the 180th meridian has the tiles on both sides', () {
    const area = RegionArea(176, -19, -178, -12);
    const tiles = RegionTiles('a', 5, 5, 0);
    final columns = {for (final (_, x, _) in tiles.over(area)) x};
    expect(columns, {31, 0});
    expect(tiles.covers(area, 5, 31, 17), isTrue);
    expect(tiles.covers(area, 5, 15, 17), isFalse);
    for (final (z, x, y) in const RegionTiles('a', 0, 6, 1).over(area)) {
      expect(const RegionTiles('a', 0, 6, 1).covers(area, z, x, y), isTrue);
    }
  });

  test('a region has what the edits and the hills of its style draw', () async {
    final server = await RegionServer.start();
    final folder = await _folder();
    final offline = VmapOffline(VmapConfig(cache: VmapCache(folder.path)));
    await offline
        .download(
          VmapRegion(
            name: 'erbil',
            bounds: _erbil,
            maxZoom: 7,
            style: VmapStyle.url(
              server.style,
              hills: VmapHills(
                tiles: '${server.address}/high/{z}/{x}/{y}',
                maxZoom: 2,
              ),
              edits: const [VmapStyleEdit.layout('name', 'text-field', 'A')],
            ),
          ),
        )
        .drain<void>();
    expect(server.asked, contains('/high/0/0/0'));
    expect(server.asked.where((p) => p.startsWith('/fonts/')).toSet(), {
      '/fonts/Some%20Regular/0-255.pbf',
    });
  });

  test('regions need a cache to be kept in', () {
    expect(VmapOffline(const VmapConfig()).regions(), throwsStateError);
  });
}
