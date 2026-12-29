@Tags(['gpu'])
library;

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart' hide Retry;
import 'package:vmap/src/gpu/gpu_buffers.dart';
import 'package:vmap/src/gpu/gpu_uniforms.dart';
import 'package:vmap/src/gpu/line_ramps.dart';
import 'package:vmap/src/gpu/pixel_texture.dart';
import 'package:vmap/src/gpu/sdf_text_gpu.dart';
import 'package:vmap/src/labels/sdf_text.dart';
import 'package:vmap/src/platform.dart' show imageFromRgba;
import 'package:vmap/src/style/expr.dart';
import 'package:vmap/src/style/sprites.dart';
import 'package:vmap/src/style/style_model.dart';
import 'package:vmap/src/text/glyphs/glyph_pbf.dart';

import 'support/gpu.dart';

void main() {
  setUp(() {
    Retry.first = const Duration(milliseconds: 20);
    addTearDown(() {
      Retry.first = const Duration(seconds: 1);
      debugPixelRefusals = 0;
    });
  });

  final sheet = StyleSheet.compile({
    'version': 8,
    'sources': {
      'mine': {'type': 'vector', 'tiles': <String>[]},
    },
    'layers': [
      {
        'id': 'dashes',
        'type': 'line',
        'source': 'mine',
        'source-layer': 'a',
        'paint': {
          'line-dasharray': [2, 1],
        },
      },
    ],
  });

  test('dashes a GPU had no room for are asked for again', () async {
    final failures = <Object>[];
    final ramps = LineRamps(failures.add);
    debugPixelRefusals = 2;
    ramps.update(sheet, EvalContext());
    expect(ramps.texture, isNull);
    ramps.update(sheet, EvalContext());
    expect(debugPixelRefusals, 1, reason: 'not at once');
    for (var i = 0; i < 100 && ramps.texture == null; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
      ramps.update(sheet, EvalContext());
    }
    expect(ramps.texture, isNotNull);
    expect(failures, hasLength(1));
  }, skip: gpuSkip);

  test('icons a GPU had no room for are asked for again', () async {
    final failures = <Object>[];
    final image = await imageFromRgba(Uint8List(4 * 4 * 4), 4, 4);
    final sprites = SpriteTextures(LineRamps(failures.add), failures.add)
      ..sheet = SpriteSheet(image, const {})
      ..blank;
    debugPixelRefusals = 1;
    for (var i = 0; i < 100 && sprites.texture == null; i++) {
      sprites.current();
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(sprites.texture, isNotNull);
    expect(failures, hasLength(1));
  }, skip: gpuSkip);

  test('letters stay whole where a larger atlas is refused', () async {
    final (library, device) = await gpuDevice(GpuHeap());
    var refuses = false;
    final text = SdfTextGpu(
      device,
      library,
      guard: <T>(lost, draw) => refuses ? lost : draw(),
    )..build();
    final view = squareView(64);
    KeptText keep(int codePoint) {
      final kept = text.keep(1);
      kept.add(GlyphPbf.firstFace, codePoint, 0, 0, 0);
      return kept;
    }

    final glyphs = SquareGlyphs(120);
    void begin() => text.begin(const ui.Size(64, 64), 1, glyphs, view);
    begin();
    final first = keep(0x4E00);
    for (var i = 1; i < 200; i++) {
      keep(0x4E00 + i);
    }
    refuses = true;
    begin();
    expect(first.by, same(text), reason: 'its place is still good');
    refuses = false;
    begin();
    expect(first.by, isNull, reason: 'placed anew in the larger one');
    text.dispose();
  }, skip: gpuSkip);
}
