import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/widget/style_dissolve.dart';
import 'package:vmap/vmap.dart';

/// A network that never answers.
class _Slow extends Fake implements HttpClient {
  _Slow(this.never);

  final Future<Never> never;

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) => never;

  @override
  void close({bool force = false}) {}
}

VmapStyle _plain(String color) => VmapStyle.json({
  'version': 8,
  'transition': {'duration': 0},
  'sources': <String, Object?>{},
  'layers': [
    {
      'id': 'ground',
      'type': 'background',
      'paint': {'background-color': color},
    },
  ],
});

void main() {
  for (final (name, fade) in const [
    ('the old picture dissolves', Duration(milliseconds: 200)),
    ('without a time the new style is there at once', Duration.zero),
  ]) {
    testWidgets(name, (tester) async {
      final key = GlobalKey();
      Widget map(String color) => RepaintBoundary(
        key: key,
        child: Vmap(
          style: _plain(color),
          attribution: false,
          rendering: VmapRenderOptions(
            renderer: VmapRenderer.canvas,
            styleFade: fade,
          ),
        ),
      );
      Future<int> red() async {
        final on =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final data = await tester.runAsync(() async {
          final image = on.toImageSync();
          final data = (await image.toByteData())!;
          image.dispose();
          return data;
        });
        return data!.getUint8(0);
      }

      Future<void> load() async {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();
      }

      await tester.pumpWidget(map('#ff0000'));
      await load();
      await tester.pump(const Duration(seconds: 1));
      expect(await red(), 255);

      await tester.pumpWidget(map('#000000'));
      await load();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        await red(),
        fade == Duration.zero ? 0 : allOf(greaterThan(60), lessThan(200)),
      );
      await tester.pump(const Duration(milliseconds: 150));
      await tester.pump();
      expect(await red(), 0);
      expect(
        find.descendant(
          of: find.byType(StyleDissolve),
          matching: find.byType(CustomPaint),
        ),
        findsNothing,
      );
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets('it waits for the new tiles, and moves along', (tester) async {
    final controller = VmapController(
      const VmapCamera(center: LatLng(0, 0), zoom: 3),
    );
    addTearDown(controller.dispose);
    final key = GlobalKey();
    Widget map(VmapStyle style) => RepaintBoundary(
      key: key,
      child: Vmap(
        controller: controller,
        style: style,
        attribution: false,
        rendering: const VmapRenderOptions(
          renderer: VmapRenderer.canvas,
          styleFade: Duration(milliseconds: 200),
        ),
      ),
    );
    // Whether the map is red at each of these heights, in its middle.
    Future<List<bool>> redAt(List<int> heights) async {
      final on =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final data = await tester.runAsync(() async {
        final image = on.toImageSync();
        final data = (await image.toByteData())!;
        image.dispose();
        return data;
      });
      return [
        for (final y in heights) data!.getUint8((y * 800 + 400) * 4) > 200,
      ];
    }

    // The northern half is red.
    await tester.pumpWidget(
      map(
        VmapStyle.json(const {
          'version': 8,
          'sources': {
            'north': {
              'type': 'geojson',
              'data': {
                'type': 'Polygon',
                'coordinates': [
                  [
                    [-170, 0],
                    [170, 0],
                    [170, 80],
                    [-170, 80],
                    [-170, 0],
                  ],
                ],
              },
            },
          },
          'layers': [
            {
              'id': 'north',
              'type': 'fill',
              'source': 'north',
              'paint': {'fill-color': '#ff0000'},
            },
          ],
        }),
      ),
    );
    for (var i = 0; i < 100 && !(await redAt([250])).single; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
    await tester.pump(const Duration(seconds: 1));
    expect(await redAt([250, 350]), [true, false]);

    // One whose tiles never come.
    final asked = Completer<Never>();
    final style = VmapStyle.json(const {
      'version': 8,
      'transition': {'duration': 0},
      'sources': {
        'slow': {
          'type': 'vector',
          'tiles': ['http://127.0.0.1:1/{z}/{x}/{y}'],
        },
      },
      'layers': [
        {
          'id': 'ground',
          'type': 'background',
          'paint': {'background-color': '#000000'},
        },
        {
          'id': 'slow',
          'type': 'fill',
          'source': 'slow',
          'source-layer': 'slow',
        },
      ],
    });
    await HttpOverrides.runZoned(() async {
      await tester.pumpWidget(map(style));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(await redAt([250, 350]), [true, false]);

      // The equator goes from the middle to 400 from the top.
      controller.camera = controller.camera.copyWith(
        center: controller.toLatLng(const Offset(400, 200)),
      );
      await tester.pump();
      expect(await redAt([350, 390, 410]), [true, true, false]);

      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump();
      expect(await redAt([350]), [false]);
      await tester.pumpWidget(const SizedBox.shrink());
    }, createHttpClient: (_) => _Slow(asked.future));
  });

  test('a picture is laid on where its corners are now', () {
    const from = ui.Rect.fromLTRB(0, 200, 400, 800);
    const to = [
      Offset(60, 250),
      Offset(380, 230),
      Offset(500, 900),
      Offset(-80, 860),
    ];
    final matrix = Matrix4.fromFloat64List(onto(from, to));
    for (final (i, corner) in [
      from.topLeft,
      from.topRight,
      from.bottomRight,
      from.bottomLeft,
    ].indexed) {
      final at = MatrixUtils.transformPoint(matrix, corner);
      expect((at - to[i]).distance, lessThan(1e-6));
    }
  });
}
