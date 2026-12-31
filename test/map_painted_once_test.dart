import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/widget/map_painter.dart';
import 'package:vmap/vmap.dart';

const _paris = VmapCamera(center: LatLng(48.86, 2.34), zoom: 10);

/// Paints the page's objects again beside Flutter's own painting, as a glass
/// bar does with the page behind it.
class _Again extends PaintingContext {
  _Again(super.containerLayer, super.estimatedBounds);

  void end() => stopRecordingIfNeeded();
}

void main() {
  testWidgets('a map painted again without a change is drawn once', (
    tester,
  ) async {
    final controller = VmapController(_paris);
    addTearDown(controller.dispose);
    final engine = VmapEngine(
      style: const VmapStyle.json({
        'version': 8,
        'sources': <String, Object?>{},
        'layers': [
          {
            'id': 'land',
            'type': 'background',
            'paint': {'background-color': '#2060f0'},
          },
        ],
      }),
      rendering: const VmapRenderOptions(renderer: VmapRenderer.canvas),
    );
    addTearDown(engine.dispose);
    late StateSetter rebuild;
    var width = 60.0;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: StatefulBuilder(
            builder: (context, setState) {
              rebuild = setState;
              return SizedBox(
                width: width,
                height: 40,
                child: Vmap(
                  controller: controller,
                  engine: engine,
                  attribution: false,
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    int drawn() => engine.stats.timings.frames;

    final map = tester.renderObject(
      find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is MapPainter,
      ),
    );
    // The colours of three points of the map, painted again at [offset].
    Future<List<int>> again(Offset offset) async {
      const area = Rect.fromLTWH(0, 0, 100, 60);
      final layer = OffsetLayer();
      final context = _Again(layer, area);
      map.paint(context, offset);
      context.end();
      final bytes = await tester.runAsync(() async {
        final image = layer.toImageSync(area);
        final bytes = await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        );
        image.dispose();
        return bytes!;
      });
      layer.dispose();
      return [
        for (final (x, y) in const [(2, 2), (30, 20), (64, 44)])
          bytes!.getUint32((y * 100 + x) * 4, Endian.big),
      ];
    }

    const land = 0x2060f0ff;
    final before = drawn();
    expect(await again(Offset.zero), [land, land, 0]);
    expect(await again(const Offset(8, 8)), [0, land, land]);
    expect(drawn(), before, reason: 'nothing changed');

    controller.camera = _paris.copyWith(zoom: 11);
    await tester.pump();
    expect(drawn(), before + 1, reason: 'the camera moved');
    await again(Offset.zero);
    expect(drawn(), before + 1);

    rebuild(() => width = 80);
    await tester.pump();
    final resized = drawn();
    expect(resized, greaterThan(before + 1), reason: 'another size');
    expect(await again(Offset.zero), [land, land, 0]);
    expect(drawn(), resized);
  });
}
