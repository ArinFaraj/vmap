@TestOn('vm')
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/options.dart';
import 'package:vmap/src/platform/kept_files.dart';
import 'package:vmap/src/style/style_sources.dart';
import 'package:vmap/src/tiles/disk_cache.dart';
import 'package:vmap/src/tiles/tile_store.dart';

void main() {
  setUp(() => HttpOverrides.global = null);

  late Directory folder;
  late HttpServer server;
  setUp(() async {
    folder = await Directory.systemTemp.createTemp('vmap-cache');
    addTearDown(() => folder.delete(recursive: true));
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((request) {
      request.response
        ..add(Uint8List(1000))
        ..close();
    });
  });

  VmapNetworkOptions config(int? limit) =>
      VmapConfig(cache: VmapCache(folder.path, maxBytes: limit)).network;

  TileStore store(int? limit) {
    final store = TileStore.vector(
      'http://127.0.0.1:${server.port}/{z}/{x}/{y}',
      cover: const TileCover(),
      config: config(limit),
    );
    addTearDown(store.close);
    return store;
  }

  int size() => folder
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => !f.path.contains('/offline/'))
      .fold(0, (sum, f) => sum + f.lengthSync());

  File fileAt(TileStore store, int z, int x, int y) =>
      File(store.fileOf(z, x, y)!);

  test('the cache stays under its limit, the oldest going first', () async {
    final tiles = store(20000);
    final region = File(
      RegionFiles.tile(RegionFiles(folder.path).tiles('a'), 1, 1, 1),
    )..createSync(recursive: true);
    region.writeAsBytesSync(Uint8List(30000));
    final other = File('${folder.path}/mine.db')
      ..writeAsBytesSync(Uint8List(1000));
    final cache = DiskCache.of(config(20000))!;
    final before = DateTime.now().subtract(const Duration(days: 1));
    for (var x = 0; x < 60; x++) {
      await tiles.read(6, x, 0);
      final file = fileAt(tiles, 6, x, 0);
      for (var i = 0; i < 100 && !file.existsSync(); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      file.setLastModifiedSync(before.add(Duration(minutes: x)));
      // Looked at again and again, so the last to go.
      await tiles.read(6, 0, 0);
      await Future<void>.delayed(const Duration(milliseconds: 5));
      await cache.settled;
      expect(size() - 1000, lessThanOrEqualTo(20000), reason: 'after $x');
    }
    expect(fileAt(tiles, 6, 0, 0).existsSync(), isTrue);
    expect(fileAt(tiles, 6, 59, 0).existsSync(), isTrue);
    expect(fileAt(tiles, 6, 5, 0).existsSync(), isFalse);
    expect(region.existsSync(), isTrue);
    expect(other.existsSync(), isTrue);
  });

  test('tiles kept with downloadRegion outlast the limit', () async {
    final tiles = store(5000);
    for (var x = 0; x < 10; x++) {
      expect(await tiles.keep(6, x, 0), isTrue);
    }
    for (var x = 10; x < 30; x++) {
      await tiles.read(6, x, 0);
    }
    await Future<void>.delayed(const Duration(milliseconds: 200));
    await DiskCache.of(config(5000))!.settled;
    for (var x = 0; x < 10; x++) {
      expect(fileAt(tiles, 6, x, 0).existsSync(), isTrue);
    }
    expect(size(), lessThanOrEqualTo(15000));
  });

  test('files written while the cache is trimmed are trimmed too', () async {
    final tiles = Directory('${folder.path}/tiles-a')..createSync();
    final cache = DiskCache.of(config(5000))!;
    var written = 0;
    void write() {
      File('${tiles.path}/${written++}').writeAsBytesSync(Uint8List(1000));
      cache.grew(1000);
    }

    for (var i = 0; i < 300; i++) {
      write();
    }
    var settled = false;
    final done = cache.settled.then((_) => settled = true);
    while (!settled && written < 600) {
      write();
      await Future<void>.delayed(Duration.zero);
    }
    await done;
    expect(size(), lessThanOrEqualTo(5000));
  });

  test('a cache without a limit is not looked through', () {
    expect(DiskCache.of(config(null)), isNull);
  });
}
