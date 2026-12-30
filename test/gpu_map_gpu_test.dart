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
      expect(await _framesToRest(paint), inInclusiveRange(1, 40));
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
      expect(await _framesToRest(paint), inInclusiveRange(1, 40));
      for (var i = 0; i < 3; i++) {
        expect(await paint(), isFalse);
        expect(map.sdfText, isNull);
      }
      map.dispose();
    },
  );
}

/// How many frames the map asks for until it is at rest.
Future<int> _framesToRest(Future<bool> Function() paint) async {
  var frames = 1;
  while (await paint()) {
    if (++frames > 200) break;
  }
  return frames;
}
