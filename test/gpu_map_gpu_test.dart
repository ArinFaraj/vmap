@Tags(['gpu'])
library;

import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/gpu/gpu_buffers.dart';
import 'package:vmap/src/gpu/gpu_map.dart';

import 'support/gpu.dart';

void main() {
  test(
    "the first frame makes only the map's pipelines, the second warms up, "
    "and the third makes the text's, its labels on the canvas until then",
    skip: gpuSkip,
    () async {
      final (library, _) = await gpuDevice();
      final heap = GpuHeap();
      final map = GpuMap.withShaders(library, heap);
      final frame = blankFrame(squareView(64));
      final canvas = ui.Canvas(ui.PictureRecorder());
      Future<bool> paint() => paintAfterGpu(map, heap, canvas, frame);

      for (final reason in ['the warm up to come', 'the text to come']) {
        expect(await paint(), isTrue, reason: reason);
        expect(map.sdfText, isNull);
        expect(map.textIntoMap(), isFalse);
      }

      expect(await paint(), isFalse);
      expect(map.sdfText, isNotNull);
      expect(map.textIntoMap(), isTrue);
      map.dispose();
    },
  );

  test(
    'with the labels hidden the text pipeline is never made',
    skip: gpuSkip,
    () async {
      final (library, _) = await gpuDevice();
      final heap = GpuHeap();
      final map = GpuMap.withShaders(library, heap);
      final frame = blankFrame(squareView(64), labelsVisible: false);
      final canvas = ui.Canvas(ui.PictureRecorder());
      Future<bool> paint() => paintAfterGpu(map, heap, canvas, frame);

      expect(await paint(), isTrue, reason: 'the warm up to come');
      expect(await paint(), isFalse);
      for (var i = 0; i < 3; i++) {
        expect(await paint(), isFalse);
        expect(map.sdfText, isNull);
      }
      map.dispose();
    },
  );

  test(
    'a map at rest asks for the frames that draw ahead by itself, and is not '
    'busy with it',
    skip: gpuSkip,
    () async {
      final (library, _) = await gpuDevice();
      final heap = GpuHeap();
      final map = GpuMap.withShaders(library, heap);
      final frame = blankFrame(squareView(64));
      final canvas = ui.Canvas(ui.PictureRecorder());
      var asked = 0;
      map.onNeedsFrame = () => asked++;
      Future<bool> paint() => paintAfterGpu(map, heap, canvas, frame);

      while (await paint()) {}
      expect(map.drawsAhead, isTrue);
      expect(frame.stats.compiling, isTrue);

      final clock = Stopwatch()..start();
      while (map.drawsAhead) {
        final before = asked;
        while (asked == before) {
          await Future<void>.delayed(const Duration(milliseconds: 1));
          if (clock.elapsed.inSeconds > 10) fail('asks for no frame');
        }
        expect(await paint(), isFalse);
      }
      expect(frame.stats.compiling, isFalse);
      final last = asked;
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(asked, last);
      map.dispose();
    },
  );

  test(
    'a frame shown again does not count as a change, which would keep the '
    'draws ahead waiting',
    skip: gpuSkip,
    () async {
      final (library, _) = await gpuDevice();
      final heap = GpuHeap();
      final map = GpuMap.withShaders(library, heap);
      addTearDown(map.dispose);
      final frame = blankFrame(squareView(64));
      final canvas = ui.Canvas(ui.PictureRecorder());
      Future<bool> paint() async =>
          frame.stats.busy = await paintAfterGpu(map, heap, canvas, frame);

      while (await paint()) {}
      map.debugReuseFrames = true;
      var again = 0;
      for (var i = 0; i < 8; i++) {
        if (await paint()) again++;
        expect(map.changing, isFalse);
      }
      expect(again, greaterThan(2));

      map.debugReuseFrames = false;
      await paint();
      frame.stats.busy = true;
      await paint();
      expect(map.changing, isTrue);
    },
  );
}
