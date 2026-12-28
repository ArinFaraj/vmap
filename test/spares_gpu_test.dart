@Tags(['gpu'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/gpu/gpu_shim/gpu.dart' as gpu;
import 'package:vmap/src/gpu/spares.dart';

import 'support/gpu.dart';

void main() {
  testWidgets('a spare waits for the next pass and then goes', skip: !hasGpu, (
    tester,
  ) async {
    await tester.runAsync(() async {
      final (_, device) = await gpuDevice();
      gpu.Texture depth(int size) => spares.take(
        (size, size),
        () => device.scratch(
          size,
          size,
          gpu.gpuContext.defaultDepthStencilFormat,
          1,
        ),
      );
      spares.clear();
      final first = depth(64);
      spares.give((64, 64), first);
      expect(depth(32), isNot(same(first)));
      expect(depth(64), same(first));
      expect(depth(64), isNot(same(first)), reason: 'it is taken');
      spares
        ..give((64, 64), first)
        ..closed();
      await Future<void>.delayed(const Duration(seconds: 1));
      expect(spares.length, 1);
      await Future<void>.delayed(const Duration(milliseconds: 2300));
      expect(spares.length, 0);
    });
  });
}
