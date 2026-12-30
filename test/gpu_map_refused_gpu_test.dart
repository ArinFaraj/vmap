@Tags(['gpu'])
library;

import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/gpu/gpu_buffers.dart';
import 'package:vmap/src/gpu/gpu_map.dart';
import 'package:vmap/src/labels/sdf_text.dart';
import 'package:vmap/src/render/map_renderer.dart';
import 'package:vmap/src/text/glyphs/glyph_pbf.dart';

import 'support/gpu.dart';

/// Past every GPU's largest texture, so the device refuses the image the
/// text is drawn into.
const _past = 1 << 17;

/// Paints [frame] with [map] until it asks the device again or, after enough
/// refusals, gives up.
Future<void> _paintPastRests(
  GpuMap map,
  ui.Canvas canvas,
  RenderFrame frame, {
  required bool Function() until,
}) async {
  final clock = Stopwatch()..start();
  while (!until() && clock.elapsed < const Duration(seconds: 10)) {
    map
      ..paint(canvas, frame)
      ..presentUntil(canvas, frame.sheet.runs.length);
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
  expect(until(), isTrue);
}

void main() {
  late GpuHeap heap;
  late GpuMap map;
  late ui.Canvas canvas;
  late List<Object> setbacks, failures;
  final frame = blankFrame(squareView(64));

  Future<void> start() async {
    final (library, _) = await gpuDevice();
    heap = GpuHeap();
    setbacks = [];
    failures = [];
    map = GpuMap.withShaders(library, heap)
      ..onSetback = setbacks.add
      ..onFailure = failures.add;
    canvas = ui.Canvas(ui.PictureRecorder());
    addTearDown(map.dispose);
    final clock = Stopwatch()..start();
    while ((await paintAfterGpu(map, heap, canvas, frame) || map.drawsAhead) &&
        clock.elapsed.inSeconds < 10) {}
  }

  test(
    'a refused frame is dropped, the last one shows, and the GPU draws on',
    skip: gpuSkip,
    () async {
      await start();
      map.presentUntil(canvas, frame.sheet.runs.length);
      final submitted = heap.submitted;
      map.debugRefusals = 1;
      await paintAfterGpu(map, heap, canvas, frame);
      expect(map.presentUntil(canvas, frame.sheet.runs.length), isTrue);
      expect(setbacks, hasLength(1));
      expect(failures, isEmpty);
      expect(heap.submitted, submitted, reason: 'a refused frame counts not');
      expect(map.supports(frame.sheet), isTrue);

      expect(map.paint(canvas, frame), isTrue, reason: 'it rests');
      expect(heap.submitted, submitted);
      await _paintPastRests(
        map,
        canvas,
        frame,
        until: () => heap.submitted > submitted + 2,
      );
      expect(setbacks, hasLength(1));
      expect(failures, isEmpty);
    },
  );

  test(
    'a device that keeps refusing hands the map to the canvas and lets go of '
    'its GPU memory',
    skip: gpuSkip,
    () async {
      await start();
      expect(heap.bytes, greaterThan(0));
      map.debugRefusals = 1000;
      await _paintPastRests(
        map,
        canvas,
        frame,
        until: () => failures.isNotEmpty,
      );
      expect(setbacks, hasLength(5));
      expect(failures, hasLength(1));
      expect(map.supports(frame.sheet), isFalse);
      expect(map.sdfText, isNull);
      expect(map.textIntoMap(), isFalse);
      expect(map.presentUntil(canvas, frame.sheet.runs.length), isFalse);
      await Future<void>.delayed(Duration.zero);
      expect(heap.bytes, 0);
    },
  );

  test(
    'a device that refuses the text sends the pass held for it',
    skip: gpuSkip,
    () async {
      await start();
      expect(map.textIntoMap(), isTrue);
      final text = map.sdfText!;
      final submitted = heap.submitted;
      final look = SdfLook(SdfLook.rgba(0xFF000000, 1), null, 0, 0, 1);
      text
        ..begin(
          ui.Size(_past.toDouble(), _past.toDouble()),
          1,
          SquareGlyphs(10),
          squareView(_past.toDouble()),
        )
        ..glyph(GlyphPbf.firstFace, 0x6C, 4, 32, 1, 0, 0, 1, look, 0, 1);

      expect(text.end(canvas, drawnBelow: true), same(canvas));
      expect(setbacks, hasLength(1));
      expect(heap.submitted, submitted + 1);
    },
  );

  test(
    'a device that refuses the textures for a new screen size draws again at '
    'one it takes',
    skip: gpuSkip,
    () async {
      await start();
      expect(
        map.paint(canvas, blankFrame(squareView(_past.toDouble()))),
        isTrue,
      );
      expect(setbacks, hasLength(1));
      final submitted = heap.submitted;
      await _paintPastRests(
        map,
        canvas,
        frame,
        until: () => heap.submitted > submitted,
      );
      expect(failures, isEmpty);
    },
  );
}
