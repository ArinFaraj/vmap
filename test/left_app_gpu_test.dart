@Tags(['gpu'])
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/gpu/gpu_buffers.dart';
import 'package:vmap/src/gpu/gpu_frames.dart';
import 'package:vmap/src/gpu/gpu_map.dart';
import 'package:vmap/vmap.dart';

import 'support/gpu.dart';

void main() {
  testWidgets(
    'on OpenGL ES the frame after an app is left sends the GPU nothing, and '
    'the map is drawn once the app is back',
    skip: !hasGpu,
    (tester) async {
      final before = GpuFrames.keepsUnseen;
      GpuFrames.keepsUnseen = true;
      addTearDown(() => GpuFrames.keepsUnseen = before);
      final library = (await tester.runAsync(
        () async => (await gpuDevice()).$1,
      ))!;
      final heap = GpuHeap();
      final controller = VmapController(
        const VmapCamera(center: LatLng(46, 7), zoom: 10),
      );
      final engine = VmapEngine(
        style: VmapStyle.json(const {
          'version': 8,
          'sources': <String, Object?>{},
          'layers': [
            {'id': 'land', 'type': 'background'},
          ],
        }),
        debugRenderer: GpuMap.withShaders(library, heap),
      );
      await tester.pumpWidget(
        Vmap(controller: controller, engine: engine, attribution: false),
      );
      Future<void> frames(int count) async {
        for (var i = 0; i < count; i++) {
          await tester.runAsync(gpuFinished);
          await tester.pump(const Duration(milliseconds: 16));
        }
      }

      await frames(20);
      final binding = tester.binding;
      final drawn = heap.submitted;
      expect(drawn, greaterThan(0));

      controller.camera = const VmapCamera(center: LatLng(46.1, 7), zoom: 10);
      expect(binding.hasScheduledFrame, isTrue);
      binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
        ..handleAppLifecycleStateChanged(AppLifecycleState.paused);
      final painted = engine.stats.gpuFramesReused;
      await frames(3);
      expect(engine.stats.gpuFramesReused, painted + 1);
      expect(heap.submitted, drawn);

      binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await frames(3);
      expect(heap.submitted, greaterThan(drawn));

      await tester.pumpWidget(const SizedBox());
      engine.dispose();
      controller.dispose();
      await tester.runAsync(gpuFinished);
    },
  );
}
