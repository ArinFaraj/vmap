@Tags(['gpu'])
library;

import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/gpu/gpu_buffers.dart';
import 'package:vmap/src/gpu/gpu_map.dart';

import 'support/gpu.dart';

void main() {
  test(
    'a map that keeps its images makes them all before its first frame',
    skip: gpuSkip,
    () async {
      final (library, _) = await gpuDevice();
      Future<List<int>> images({required bool keeps}) async {
        final heap = GpuHeap();
        final map = GpuMap.withShaders(library, heap, keepsImages: keeps);
        addTearDown(map.dispose);
        final frame = blankFrame(squareView(64));
        final canvas = ui.Canvas(ui.PictureRecorder());
        final kept = <int>[];
        for (var i = 0; i < 20; i++) {
          await paintAfterGpu(map, heap, canvas, frame);
          kept.add(map.debugKeptImages);
          if (map.images > 0) break;
        }
        return kept;
      }

      final kept = await images(keeps: true);
      expect(kept.length, greaterThan(3), reason: 'one step a call');
      expect(kept.last, 1, reason: 'there as the first frame is drawn');
      expect(await images(keeps: false), [0], reason: 'drawn at once');
    },
  );

  test('they go when memory runs short', skip: gpuSkip, () async {
    final (library, _) = await gpuDevice();
    final heap = GpuHeap();
    final map = GpuMap.withShaders(library, heap, keepsImages: true);
    addTearDown(map.dispose);
    final frame = blankFrame(squareView(64));
    final canvas = ui.Canvas(ui.PictureRecorder());
    while (map.images == 0) {
      await paintAfterGpu(map, heap, canvas, frame);
    }
    expect(map.debugKeptImages, 1);
    map.trimMemory();
    expect(map.debugKeptImages, 0);
    for (var i = 0; i < 10; i++) {
      await paintAfterGpu(map, heap, canvas, frame);
    }
    expect(map.debugKeptImages, 0, reason: 'not before a frame needs one');
    expect(map.images, greaterThan(0));
  });

  test(
    'one that changes its size as it opens is drawn at once',
    skip: gpuSkip,
    () async {
      final (library, _) = await gpuDevice();
      final heap = GpuHeap();
      final map = GpuMap.withShaders(library, heap, keepsImages: true);
      addTearDown(map.dispose);
      final canvas = ui.Canvas(ui.PictureRecorder());
      for (final side in [64.0, 72.0]) {
        await paintAfterGpu(map, heap, canvas, blankFrame(squareView(side)));
      }
      expect(map.images, greaterThan(0));
    },
  );
}
