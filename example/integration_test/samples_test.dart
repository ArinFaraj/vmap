import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vmap/vmap.dart';
import 'package:vmap_example/main.dart';

/// Opens every sample over real tiles, presses all there is to press, drags
/// and taps its map, and leaves it. Needs network. PICTURES names a folder for
/// a picture of each:
///
///     flutter test integration_test/samples_test.dart -d linux
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final random = math.Random(3);

  for (final name in samples.keys) {
    testWidgets('$name opens, takes every press and closes', (tester) async {
      final app = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(key: app, child: const ExampleApp()),
      );
      await _wait(tester, 5);
      final entry = find.text(name);
      await tester.scrollUntilVisible(entry, 200);
      await tester.tap(entry);
      await _wait(tester, 40);

      final maps = find.byType(Vmap);
      expect(maps, findsWidgets);
      await _rest(tester);
      await _save(app, name);
      final box = tester.getRect(maps.first);
      Offset inside() => Offset(
        box.left + box.width * (.2 + random.nextDouble() * .6),
        box.top + box.height * (.2 + random.nextDouble() * .5),
      );

      for (var round = 0; round < 2; round++) {
        for (final press in [
          find.bySubtype<ButtonStyleButton>(),
          find.byType(IconButton),
          find.byType(FloatingActionButton),
          find.byType(Switch),
          find.byType(ChoiceChip),
          find.byType(FilterChip),
          find.byType(ListTile),
        ]) {
          for (var i = 0; i < tester.widgetList(press).length; i++) {
            final one = press.hitTestable();
            if (i >= tester.widgetList(one).length) break;
            // Not back to the list.
            if (tester.getCenter(one.at(i)).dy < box.top) continue;
            await tester.tap(one.at(i), warnIfMissed: false);
            await _wait(tester, 12);
          }
        }
        await tester.tapAt(inside());
        await _wait(tester, 10);
        final finger = await tester.startGesture(inside());
        for (var i = 0; i < 10; i++) {
          await finger.moveBy(Offset(-8, random.nextDouble() * 16 - 8));
          await tester.pump(const Duration(milliseconds: 16));
        }
        await finger.up();
        await _wait(tester, 20);
      }
      await _rest(tester);
      await _save(app, '$name after');
      await tester.pageBack();
      await _wait(tester, 10);
      expect(find.byType(Vmap), findsNothing);
    }, timeout: const Timeout(Duration(minutes: 5)));
  }
}

Future<void> _wait(WidgetTester tester, int frames) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// Until the tiles in view are there. A sample may go on moving.
Future<void> _rest(WidgetTester tester) async {
  final watch = Stopwatch()..start();
  while (watch.elapsed < const Duration(seconds: 30)) {
    await _wait(tester, 4);
    final map = tester.widget<Vmap>(find.byType(Vmap).first);
    final stats = (map.engine ?? map.controller?.engine)?.stats;
    if (stats == null && watch.elapsed > const Duration(seconds: 6)) return;
    if (stats != null &&
        stats.tilesLoading == 0 &&
        stats.resourcesLoading == 0 &&
        watch.elapsed > const Duration(seconds: 1)) {
      return;
    }
  }
}

Future<void> _save(GlobalKey app, String name) async {
  final folder = Platform.environment['PICTURES'];
  if (folder == null) return;
  final boundary =
      app.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image = await boundary.toImage();
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  File('$folder/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
}
