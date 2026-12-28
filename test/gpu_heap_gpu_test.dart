@Tags(['gpu'])
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/gpu/gpu_buffers.dart';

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
