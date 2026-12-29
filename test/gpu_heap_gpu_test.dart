@Tags(['gpu'])
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/gpu/gpu_buffers.dart';
import 'package:vmap/src/gpu/gpu_shim/gpu.dart' as gpu;

import 'support/gpu.dart';

void main() {
  const mb = 1 << 20;

  testWidgets('room for tiles is let go after a while', skip: !hasGpu, (
    tester,
  ) async {
    await tester.runAsync(gpuDevice);
    final heap = GpuHeap();
    final ranges = [
      for (var i = 0; i < 40; i++) heap.take(mb, indices: i.isOdd),
    ];
    expect(heap.bytes, 40 * mb);
    heap.submitted = 1;
    ranges.skip(4).forEach(heap.give);
    await tester.pump(const Duration(seconds: 10));
    expect(heap.bytes, 40 * mb, reason: 'the GPU may still read it');
    heap.completed = 1;
    await tester.pump(const Duration(seconds: 2));
    expect(heap.bytes, 40 * mb, reason: 'it may be wanted at once');
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(seconds: 2));
    }
    expect(heap.bytes, lessThanOrEqualTo(12 * mb));
    expect(heap.used, 4 * mb);
    heap.clear();
  });

  testWidgets(
    'room asked back is let go without another frame',
    skip: !hasGpu,
    (tester) async {
      await tester.runAsync(() async {
        await gpuDevice();
        final before = gpu.gpuHeld;
        final heap = GpuHeap();
        final ranges = [
          for (var i = 0; i < 40; i++) heap.take(mb, indices: i.isOdd),
        ];
        heap.submitted = 2;
        ranges.skip(4).forEach(heap.give);
        ranges.length = 4;
        heap.shrink();
        expect(heap.bytes, 40 * mb, reason: 'the GPU may still read it');
        heap.finished();
        expect(heap.bytes, 40 * mb, reason: 'the last frame may read it too');
        heap.finished();
        expect(heap.bytes, 8 * mb);
        for (var i = 0; i < 80 && gpu.gpuHeld > before + 8 * mb; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 50));
        }
        expect(gpu.gpuHeld, lessThanOrEqualTo(before + 8 * mb));
        heap.clear();
      });
    },
  );

  testWidgets('new tiles fill the fullest room', skip: !hasGpu, (tester) async {
    await tester.runAsync(gpuDevice);
    final heap = GpuHeap();
    final ranges = [for (var i = 0; i < 8; i++) heap.take(mb)];
    for (final i in [0, 1, 2, 4]) {
      heap.give(ranges[i]);
    }
    expect(heap.take(mb).buffer, same(ranges[5].buffer));
    heap.clear();
  });

  testWidgets('room let go is freed while the app rests', skip: !hasGpu, (
    tester,
  ) async {
    await tester.runAsync(() async {
      await gpuDevice();
      final before = gpu.gpuHeld;
      _takeAndClose(60 * mb);
      expect(gpu.gpuHeld, before + 60 * mb);
      for (var i = 0; i < 80 && gpu.gpuHeld > before; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      expect(gpu.gpuHeld, lessThanOrEqualTo(before));
    });
  });

  test('a phone keeps fewer tiles out of view than a desktop', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    final desktop = GpuHeap.idleLimits;
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final phone = GpuHeap.idleLimits;
    debugDefaultTargetPlatformOverride = null;
    expect(phone.most, lessThan(desktop.most));
    expect(phone.kept, lessThan(phone.most));
  });
}

void _takeAndClose(int bytes) {
  final heap = GpuHeap();
  final first = heap.take(4 << 20).buffer;
  while (heap.bytes < bytes) {
    heap.take(4 << 20);
  }
  heap.clear();
  gpu.collectSoon(first);
}
