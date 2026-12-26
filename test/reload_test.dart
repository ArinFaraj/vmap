@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/vmap.dart';

import 'support/region_server.dart';

void main() {
  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    HttpOverrides.global = null;
  });

  test('loading again asks for the heights of the ground too', () async {
    final server = await RegionServer.start();
    server.instead = (path) => path != '/style.json'
        ? null
        : (200, jsonEncode({...server.document, 'layers': <Object?>[]}));
    final engine = VmapEngine(style: VmapStyle.url(server.style));
    addTearDown(engine.dispose);
    Future<void> asked(int times) async {
      final watch = Stopwatch()..start();
      while (server.asked.where((p) => p == '/dem.json').length < times) {
        if (watch.elapsed.inSeconds > 5) fail('not asked $times times');
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    }

    await asked(1);
    engine.reload();
    await asked(2);
  });
}
