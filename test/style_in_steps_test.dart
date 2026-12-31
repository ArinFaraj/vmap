import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/engine.dart';
import 'package:vmap/src/style/style_compiler.dart';
import 'package:vmap/src/style/style_model.dart';
import 'package:vmap/vmap.dart';

VmapStyle _style(String color, {bool passesOver = false}) => VmapStyle.json({
  'version': 8,
  if (!passesOver) 'transition': {'duration': 0},
  'sources': {
    'base': {
      'type': 'geojson',
      'data': {'type': 'FeatureCollection', 'features': <Object?>[]},
      'attribution': color,
    },
  },
  'layers': [
    for (var i = 0; i < 400; i++)
      {
        'id': 'land$i',
        'type': 'background',
        'paint': {
          'background-color': color,
          'background-opacity': [
            'interpolate',
            ['linear'],
            ['zoom'],
            for (var stop = 0; stop < 24; stop++) ...[stop, stop / 24],
          ],
        },
      },
  ],
});

VmapOverlay _line(double longitude) => VmapOverlay(
  sources: {
    'own': {
      'type': 'geojson',
      'attribution': 'own',
      'data': {
        'type': 'LineString',
        'coordinates': [
          [5, 52],
          [longitude, 52],
        ],
      },
    },
  },
  layers: const [
    {'id': 'own', 'type': 'line', 'source': 'own'},
  ],
);

VmapEngine _engine({required bool inSteps}) => VmapEngine(
  style: _style('#eeeeee'),
  config: VmapConfig(
    rendering: VmapRenderOptions(
      renderer: VmapRenderer.canvas,
      styleInSteps: inSteps,
    ),
  ),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> until(bool Function() there) async {
    for (var turn = 0; !there(); turn++) {
      expect(turn, lessThan(2000));
      await Future<void>.delayed(const Duration(milliseconds: 1));
    }
  }

  test('layer by layer it is the sheet that is compiled at once', () {
    final document = _style('#112233').document!;
    final compiler = StyleCompiler(document);
    expect(compiler.steps().length, greaterThan(400));
    final whole = StyleSheet.compile(document);
    expect(compiler.sheet.shape, whole.shape);
    expect(compiler.sheet.backgrounds.length, whole.backgrounds.length);
  });

  test('others get their turn while a style is taken in', () async {
    final engine = _engine(inSteps: true);
    addTearDown(engine.dispose);
    await until(() => engine.styleLoaded);
    expect(engine.stylesLoaded, 1);
    expect(engine.attributions, ['#eeeeee']);

    // The one before stays until all of the next is there, and what the app
    // changes meanwhile is on both.
    engine.style = _style('#222222');
    engine.overlay = _line(6);
    expect(engine.stylesLoaded, 1);
    expect(engine.attributions, ['#eeeeee', 'own']);
    await until(() => engine.stylesLoaded == 2);
    expect(engine.attributions, ['#222222', 'own']);
  });

  test('colours pass over only in a style that is taken at once', () async {
    for (final inSteps in [false, true]) {
      final engine = _engine(inSteps: inSteps);
      addTearDown(engine.dispose);
      await until(() => engine.styleLoaded);
      engine.style = _style('#222222', passesOver: true);
      await until(() => engine.stylesLoaded == 2);
      expect(engine.debugTransitions, !inSteps);
      expect(engine.attributions, ['#222222']);
    }
  });

  test('one that is replaced or left is not taken in any more', () async {
    final engine = _engine(inSteps: true);
    await until(() => engine.styleLoaded);
    engine.style = _style('#222222');
    await Future<void>.delayed(Duration.zero);
    engine.style = _style('#333333');
    await until(() => engine.stylesLoaded == 2);
    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(engine.stylesLoaded, 2);
    expect(engine.attributions, ['#333333']);
    engine
      ..style = _style('#444444')
      ..dispose();
    await Future<void>.delayed(const Duration(milliseconds: 60));
  });
}
