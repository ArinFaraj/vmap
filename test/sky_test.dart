import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/canvas/backdrop.dart';
import 'package:vmap/src/style/expr.dart';
import 'package:vmap/src/style/style_model.dart';

void main() {
  const width = 4, height = 400;
  final sky = SkyPaint.of({
    'sky-color': '#0000ff',
    'horizon-color': '#ff0000',
    'sky-horizon-blend': 0.5,
  });
  const band = height * 0.5 / 2;

  Future<void> check(double horizon, double bottom) async {
    final recorder = ui.PictureRecorder();
    Backdrop(EvalContext()).drawSky(
      ui.Canvas(recorder),
      sky,
      ui.Size(width + 0.0, height + 0.0),
      ui.Rect.fromLTRB(0, 0, width + 0.0, bottom),
      horizonY: horizon,
    );
    final image = await recorder.endRecording().toImage(width, height);
    final bytes = (await image.toByteData())!;
    for (var y = 0; y < height; y++) {
      final at = y * width * 4;
      final reason = 'row $y, horizon $horizon, bottom $bottom';
      if (y >= bottom) {
        expect(bytes.getUint8(at + 3), 0, reason: reason);
        continue;
      }
      final t = ((y + 0.5 - horizon + band) / band).clamp(0.0, 1.0);
      final low = math.pow(t, 2) * 255;
      expect(bytes.getUint8(at), closeTo(low, 2.5), reason: reason);
      expect(bytes.getUint8(at + 2), closeTo(255 - low, 2.5), reason: reason);
      expect(bytes.getUint8(at + 3), 255, reason: reason);
    }
  }

  test('the sky turns to its horizon colour over its band', () async {
    await check(300, 300);
    await check(height + 0.0, height + 0.0);
  });

  test('a band the screen cuts keeps its colours', () async {
    await check(40, 40);
    await check(450, height + 0.0);
    await check(600, height + 0.0);
  });

  test('under the horizon the sky goes on', () async {
    await check(200, 300);
    await check(-50, 100);
  });
}
