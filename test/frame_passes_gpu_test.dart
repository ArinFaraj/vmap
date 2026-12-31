@Tags(['gpu'])
library;

import 'dart:async';

import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/gpu/gpu_buffers.dart';
import 'package:vmap/src/gpu/frame_show.dart';
import 'package:vmap/src/gpu/gpu_frames.dart';
import 'package:vmap/src/gpu/gpu_map_pass.dart';
import 'package:vmap/src/gpu/gpu_shim/gpu.dart' as gpu;
import 'package:vmap/src/gpu/sdf_text_gpu.dart';
import 'package:vmap/src/labels/sdf_text.dart';
import 'package:vmap/src/text/glyphs/glyph_pbf.dart';

import 'support/gpu.dart';

const _side = 64.0, _ink = 10, _baseline = 32.0;

void main() {
  // Impeller on Vulkan begins every pass on a texture as the first one made
  // for it, so a second pass that asks to keep the texture clears it. A
  // frame draws all of an image in one pass.
  test(
    'an image keeps what was drawn before a layer laid over it and its text',
    skip: gpuSkip,
    () async {
      final heap = GpuHeap();
      final (library, device) = await gpuDevice(heap);
      final text = SdfTextGpu(device, library, guard: unguarded)..build();
      final glyphs = SquareGlyphs(_ink);
      final view = squareView(_side);
      final frame = blankFrame(view);
      final sheet = frame.sheet;
      final canvas = ui.Canvas(ui.PictureRecorder());

      /// A black square drawn in [pass] with its left edge at [x].
      void square(TextPass pass, double x) {
        text.begin(const ui.Size(_side, _side), 1, glyphs, view);
        final look = SdfLook(SdfLook.rgba(0xFF000000, 1), null, 0, 0, 1);
        text
          ..glyph(
            GlyphPbf.firstFace,
            0x6C,
            x,
            _baseline,
            1,
            0,
            0,
            1,
            look,
            0,
            1,
          )
          ..drawInto(pass)
          ..end(canvas);
      }

      void squareIn(MapPass pass, double x) =>
          square(TextPass.on(pass.renderPass), x);

      final frames = GpuFrames(multisample: false)
        ..size(device, _side.toInt(), _side.toInt());
      final layers = frames.begin(
        passOn: (pass, {required before}) =>
            MapPass(device, pass, frame, Float64List(16)),
      );
      layers.each((into) => squareIn(into, 4));
      layers.apart(0.5, (into) => squareIn(into, 20));
      layers.each((into) => squareIn(into, 36));
      frames.finish(layers, view, const [], heap, textRun: sheet.labelsRun);
      square(frames.shown.textPass!, 50);

      final recorder = ui.PictureRecorder();
      frames.shown.presentUntil(
        ui.Canvas(recorder),
        sheet.runs.length,
        warps: false,
      );
      expect(frames.shown.textPass, isNull);
      await gpuFinished();
      final image = await recorder.endRecording().toImage(
        _side.toInt(),
        _side.toInt(),
      );
      final pixels = (await image.toByteData())!;
      int alpha(double x) {
        final column = (x + _ink / 2).floor();
        final row = (_baseline - _ink / 2).floor();
        return pixels.getUint8((row * _side.toInt() + column) * 4 + 3);
      }

      expect(alpha(4), 255, reason: 'drawn before the layer laid over');
      expect(alpha(20), closeTo(128, 2), reason: 'the layer, half there');
      expect(alpha(36), 255, reason: 'drawn after the layer');
      expect(alpha(50), 255, reason: 'the text');
      expect(alpha(-6), 0);
    },
  );

  for (final multisample in [false, true]) {
    test(
      'while tiles fade in, an image is part what it was and part what it is'
      '${multisample ? ', multisampled' : ''}',
      skip: gpuSkip,
      () async {
        final heap = GpuHeap();
        final (library, device) = await gpuDevice(heap);
        final text = SdfTextGpu(device, library, guard: unguarded)..build();
        final glyphs = SquareGlyphs(_ink);
        final view = squareView(_side);
        final frame = blankFrame(view);
        final sheet = frame.sheet;
        final canvas = ui.Canvas(ui.PictureRecorder());
        void squareIn(MapPass pass, double x) {
          text.begin(const ui.Size(_side, _side), 1, glyphs, view);
          final look = SdfLook(SdfLook.rgba(0xFF000000, 1), null, 0, 0, 1);
          text
            ..glyph(
              GlyphPbf.firstFace,
              0x6C,
              x,
              _baseline,
              1,
              0,
              0,
              1,
              look,
              0,
              1,
            )
            ..drawInto(TextPass.on(pass.renderPass))
            ..end(canvas);
        }

        final frames = GpuFrames(multisample: multisample)
          ..size(device, _side.toInt(), _side.toInt());
        frames.sample(device, frames.multisamples, onSettled: () {});
        final was = <MapPass>{};
        final layers = frames.begin(
          mix: 0.25,
          passOn: (pass, {required before}) {
            final made = MapPass(device, pass, frame, Float64List(16));
            if (before) was.add(made);
            return made;
          },
        );
        // The text's quads live in a ring of buffers, one a draw, so the
        // squares are fewer than the ring is long.
        layers.each((into) {
          if (was.contains(into)) squareIn(into, 4);
        });
        layers.each((into) {
          if (!was.contains(into)) squareIn(into, 20);
        });
        layers.apart(0.5, (into) {
          if (was.contains(into)) squareIn(into, 36);
        });
        frames.finish(
          layers,
          view,
          const [],
          heap,
          textRun: sheet.runs.length + 1,
        );

        final recorder = ui.PictureRecorder();
        frames.shown.presentUntil(
          ui.Canvas(recorder),
          sheet.runs.length,
          warps: false,
        );
        await gpuFinished();
        final image = await recorder.endRecording().toImage(
          _side.toInt(),
          _side.toInt(),
        );
        final pixels = (await image.toByteData())!;
        int alpha(double x) {
          final column = (x + _ink / 2).floor();
          final row = (_baseline - _ink / 2).floor();
          return pixels.getUint8((row * _side.toInt() + column) * 4 + 3);
        }

        expect(alpha(4), closeTo(191, 2), reason: 'only in what it was');
        expect(alpha(20), closeTo(64, 2), reason: 'only in what it is');
        expect(alpha(36), closeTo(96, 2), reason: 'a layer laid over what was');
        expect(alpha(-6), 0);
      },
    );
  }

  test('a frame shown keeps no pass once it is sent', skip: gpuSkip, () async {
    final heap = GpuHeap();
    final (_, device) = await gpuDevice(heap);
    final frame = blankFrame(squareView(_side));
    final frames = GpuFrames(multisample: true);
    addTearDown(frames.dispose);
    WeakReference<Object> draw() {
      frames
        ..size(device, _side.toInt(), _side.toInt())
        ..sample(device, true, onSettled: () {});
      final layers = frames.begin(
        passOn: (pass, {required before}) =>
            MapPass(device, pass, frame, Float64List(16)),
      );
      final commands = WeakReference<Object>(layers.images.last.commands);
      frames.finish(layers, frame.view, const [], heap, textRun: 1);
      frames.shown.sendText();
      return commands;
    }

    final commands = draw();
    await gpuFinished();
    for (var i = 0; i < 200 && commands.target != null; i++) {
      Uint8List(4 << 20);
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(frames.shown.images, 1);
    expect(commands.target, isNull);
  });

  for (final platform in [TargetPlatform.linux, TargetPlatform.android]) {
    test(
      '${platform.name} lets go of the samples once no frame is multisampled',
      skip: gpuSkip,
      () async {
        debugDefaultTargetPlatformOverride = platform;
        final waits = GpuFrames.phoneSettles;
        GpuFrames.phoneSettles = const Duration(seconds: 1);
        addTearDown(() => GpuFrames.phoneSettles = waits);
        addTearDown(() => debugDefaultTargetPlatformOverride = null);
        final heap = GpuHeap();
        final (_, device) = await gpuDevice(heap);
        final frame = blankFrame(squareView(_side));
        final frames = GpuFrames(multisample: true);
        addTearDown(frames.dispose);
        var asked = Completer<void>();
        void draw({required bool sampled}) {
          frames
            ..size(device, _side.toInt(), _side.toInt())
            ..sample(device, sampled, onSettled: () => asked.complete());
          final layers = frames.begin(
            passOn: (pass, {required before}) =>
                MapPass(device, pass, frame, Float64List(16)),
          );
          frames.finish(layers, frame.view, const [], heap, textRun: 0);
          frames.shown.sendText();
        }

        draw(sampled: true);
        if (!frames.multisamples) return;
        expect(frames.holdsSamples, isTrue);
        draw(sampled: false);
        expect(
          frames.holdsSamples,
          isTrue,
          reason: 'it may tilt again at once',
        );
        await asked.future.timeout(const Duration(seconds: 10));
        draw(sampled: false);
        expect(frames.holdsSamples, isFalse);
        asked = Completer();
        draw(sampled: true);
        expect(frames.holdsSamples, isTrue);
        await gpuFinished();
      },
    );
  }

  test(
    'what is kept is made once the size stays, and no later frame makes it again',
    skip: gpuSkip,
    () async {
      final heap = GpuHeap();
      final (_, device) = await gpuDevice(heap);
      final frame = blankFrame(squareView(_side));
      final frames = GpuFrames(multisample: true, keeps: true);
      addTearDown(frames.dispose);
      final side = _side.toInt();
      void draw() {
        frames
          ..size(device, side, side)
          ..sample(device, false, onSettled: () {});
        final layers = frames.begin(
          passOn: (pass, {required before}) =>
              MapPass(device, pass, frame, Float64List(16)),
        );
        frames.finish(layers, frame.view, const [], heap, textRun: 0);
        frames.shown.sendText();
      }

      draw();
      expect(frames.steady, isFalse, reason: 'the size may still change');
      for (var i = 0; i < 5; i++) {
        draw();
      }
      expect(frames.steady, isTrue);
      expect(frames.hasToReady, isTrue);
      expect(frames.ready(), isNull, reason: 'only makes it');
      expect(frames.hasToReady, isTrue);
      final picture = frames.ready()!.texture;
      expect(frames.hasToReady, isFalse);
      for (var i = 0; i < 10; i++) {
        draw();
        await gpuFinished();
      }
      await Future<void>.delayed(const Duration(milliseconds: 1100));
      expect(frames.debugKept, [picture]);

      frames.trim();
      expect(frames.debugKept, isEmpty);
      expect(
        frames.hasToReady,
        isFalse,
        reason: 'memory was short: not before it is needed',
      );
    },
  );

  test(
    'what the first frame is drawn into is made one image a call, and only '
    'before there is a frame',
    skip: gpuSkip,
    () async {
      final (_, device) = await gpuDevice();
      const side = 68;
      final frames = GpuFrames(multisample: true, keeps: true);
      addTearDown(frames.dispose);
      var calls = 0;
      while (frames.prepare(device, side, side)) {
        calls++;
        expect(frames.anyTarget, isNull);
      }
      expect(calls, frames.multisamples ? 4 : 2);
      expect(frames.holdsSamples, frames.multisamples);
      expect(frames.prepare(device, side, side * 2), isTrue, reason: 'anew');
      while (frames.prepare(device, side, side)) {}

      frames.size(device, side, side);
      expect(frames.anyTarget, isNotNull);
      expect(frames.holdsSamples, frames.multisamples, reason: 'not dropped');
      expect(frames.prepare(device, side * 2, side), isFalse);

      final others = GpuFrames(multisample: true);
      addTearDown(others.dispose);
      expect(others.prepare(device, side, side), isFalse, reason: 'not kept');
    },
  );

  test(
    'samples nothing can be drawn into are made again, or gone without',
    skip: gpuSkip,
    () async {
      final (_, device) = await gpuDevice(GpuHeap());
      GpuFrames.provesSamples = true;
      addTearDown(() {
        GpuFrames.provesSamples = false;
        GpuFrames.debugSpoiled = 0;
      });
      Future<(int, bool)> madeWith(int spoiled) async {
        GpuFrames.debugSpoiled = spoiled;
        final frames = GpuFrames(multisample: true)..size(device, 64, 64);
        final targets = <Object?>{};
        var asked = false;
        for (var i = 0; i < 6; i++) {
          frames.sample(device, true, onSettled: () => asked = true);
          targets.add(frames.anyTarget);
          if (!frames.sampled) break;
          asked = false;
          final commands = gpu.gpuContext.createCommandBuffer();
          frames.next.begin(commands, multisample: true);
          commands.submit();
          for (var wait = 0; wait < 20 && !asked; wait++) {
            await Future<void>.delayed(const Duration(milliseconds: 10));
          }
          if (!asked) break;
        }
        return (targets.length, frames.sampled);
      }

      expect(await madeWith(0), (1, true));
      expect(await madeWith(1), (2, true));
      expect(await madeWith(3), (4, false));
    },
  );
}
