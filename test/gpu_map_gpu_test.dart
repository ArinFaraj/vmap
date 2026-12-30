@Tags(['gpu'])
library;

import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/gpu/gpu_buffers.dart';
import 'package:vmap/src/gpu/gpu_map.dart';

import 'support/gpu.dart';

void main() {
  test(
    "the first frame makes only the map's pipelines, and the third the "
    "text's, its labels on the canvas until then",
    skip: gpuSkip,
    () async {
      final (library, _) = await gpuDevice();
      final heap = GpuHeap();
      final map = GpuMap.withShaders(library, heap);
      final frame = blankFrame(squareView(64));
      final canvas = ui.Canvas(ui.PictureRecorder());
      Future<bool> paint() => paintAfterGpu(map, heap, canvas, frame);

      for (final reason in ['the draws ahead to come', 'the text to come']) {
        expect(await paint(), isTrue, reason: reason);
        expect(map.sdfText, isNull);
        expect(map.textIntoMap(), isFalse);
      }

      await paint();
      expect(map.sdfText, isNotNull);
      expect(map.textIntoMap(), isTrue);
      await _toRest(paint);
      expect(await paint(), isFalse);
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

      expect(await paint(), isTrue, reason: 'the draws ahead to come');
      await _toRest(paint);
      for (var i = 0; i < 3; i++) {
        expect(await paint(), isFalse);
        expect(map.sdfText, isNull);
      }
      map.dispose();
    },
  );
}

/// Paints until the map asks for no more frames.
Future<void> _toRest(Future<bool> Function() paint) async {
  final clock = Stopwatch()..start();
  while (await paint()) {
    if (clock.elapsed > const Duration(seconds: 10)) fail('never at rest');
  }
}
