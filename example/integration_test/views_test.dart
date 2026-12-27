import 'dart:typed_data';

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:vmap/vmap.dart';

/// Opens the built in style over real tiles, flat, tilted and as a globe, on
/// the device the test runs on, and flies from each to the next. Needs network:
///
///     flutter test integration_test/views_test.dart -d linux
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the GPU draws a flat, a tilted and a globe view', (
    tester,
  ) async {
    final errors = <VmapError>[];
    final controller = VmapController();
    addTearDown(controller.dispose);
    final picture = GlobalKey();
    var idle = false;
    const flat = VmapCamera(center: LatLng(36.1912, 44.0092), zoom: 14);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        // Small enough for an emulator that draws without a GPU.
        child: Center(
          child: SizedBox(
            width: 240,
            height: 360,
            child: RepaintBoundary(
              key: picture,
              child: Vmap(
                controller: controller,
                initialCamera: flat,
                onIdle: () => idle = true,
                onError: errors.add,
              ),
            ),
          ),
        ),
      ),
    );

    Future<void> drawn(String view) async {
      final watch = Stopwatch()..start();
      while (!idle && watch.elapsed < const Duration(seconds: 150)) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      final boundary =
          picture.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage();
      final colors = _colors((await image.toByteData())!);
      image.dispose();
      debugPrint(
        'map_draws: $view, $colors colors, idle: $idle after '
        '${watch.elapsedMilliseconds} ms, errors: $errors',
      );
      expect(idle, isTrue, reason: '$view never came to rest');
      expect(colors, greaterThan(8), reason: '$view is nearly empty');
      expect(
        errors.where((e) => e.kind != VmapErrorKind.tiles),
        isEmpty,
        reason: view,
      );
    }

    Future<void> to(String view, VmapCamera camera) async {
      idle = false;
      final move = controller.flyTo(camera);
      var moving = true;
      move.whenComplete(() => moving = false);
      while (moving) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      await drawn(view);
    }

    await drawn('flat');
    await to(
      'tilted',
      const VmapCamera(
        center: LatLng(40.7069, -74.0113),
        zoom: 15.5,
        pitch: 60,
        bearing: 28,
      ),
    );
    await to('globe', const VmapCamera(center: LatLng(30, 20), zoom: 1.5));
    await to('flat again', flat);
  }, timeout: const Timeout(Duration(minutes: 11)));
}

/// How many colors, told apart in steps of 16, cover a two thousandth of the
/// picture each.
int _colors(ByteData rgba) {
  final counts = <int, int>{};
  for (var i = 0; i < rgba.lengthInBytes; i += 4) {
    final color =
        rgba.getUint8(i) >> 4 << 8 |
        rgba.getUint8(i + 1) >> 4 << 4 |
        rgba.getUint8(i + 2) >> 4;
    counts[color] = (counts[color] ?? 0) + 1;
  }
  final least = rgba.lengthInBytes ~/ 8000;
  return counts.values.where((n) => n > least).length;
}
