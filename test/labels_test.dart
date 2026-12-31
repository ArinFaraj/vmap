import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/labels/label_sprites.dart';
import 'package:vmap/src/labels/label_state.dart';
import 'package:vmap/src/net/net.dart' show HttpFailure;
import 'package:vmap/src/labels/labels.dart';
import 'package:vmap/src/labels/text_style.dart';
import 'package:vmap/src/options.dart';
import 'package:vmap/src/style/style_model.dart';
import 'package:vmap/src/text/glyphs/glyph_layout.dart';
import 'package:vmap/src/tiles/built_tile.dart';
import 'package:vmap/src/camera/camera.dart';
import 'package:vmap/src/camera/view.dart';
import 'package:vmap/src/camera/map_camera.dart';
import 'package:latlong2/latlong.dart';

const _size = ui.Size(400, 400);

/// A world 1024 pixels wide, so a point at world fraction f sits at 1024 * f
/// on the screen with the origin at the top left of the world.
const _zoom = 2.0;
const _world = 1024.0;

/// A marker 40 pixels square at screen pixel 200, 200.
const LabelObstacle _homeArea = (
  x: 200 / _world,
  y: 200 / _world,
  width: 40,
  height: 40,
  shiftX: 0,
  shiftY: 0,
);

final _sheet = StyleSheet.compile({
  'version': 8,
  'sources': {
    'places': {'type': 'vector', 'url': 'https://example.org/planet'},
  },
  'layers': [
    {
      'id': 'names',
      'type': 'symbol',
      'source': 'places',
      'source-layer': 'place',
      'layout': {
        'text-field': ['get', 'name'],
        'text-size': 14,
      },
    },
    {
      'id': 'roads',
      'type': 'symbol',
      'source': 'places',
      'source-layer': 'road',
      'layout': {
        'text-field': ['get', 'name'],
        'symbol-placement': 'line',
        'text-size': 14,
      },
    },
    {
      'id': 'every-road',
      'type': 'symbol',
      'source': 'places',
      'source-layer': 'road',
      'layout': {
        'text-field': ['get', 'name'],
        'symbol-placement': 'line',
        'text-size': 14,
        'text-padding': 2,
      },
    },
  ],
});

/// A label of the place layer at screen pixel [x], [y].
LabelCandidate _place(String key, String text, double x, double y, int rank) =>
    TileLabel(
      key,
      BuiltLabel(0, rank, text, 0, 0, null),
      x / _world,
      y / _world,
      0,
    );

LabelEngine _engine() => LabelEngine(const VmapTextStyle())
  ..symbols = _sheet.symbols
  ..zoomOffset = 0;

/// Paints until placing and drawing the labels has settled, and returns the
/// keys of the labels showing.
/// The screen of the tests looking straight down at [zoom], in the
/// labels' convention, centred where it is at [_zoom] with its top left at
/// the world's.
MapView _flat([double zoom = _zoom]) {
  final x = _size.width / 2 / _world, y = _size.height / 2 / _world;
  final lat = math.atan(_sinh(math.pi * (1 - 2 * y))) * 180 / math.pi;
  return VmapCamera(
    center: LatLng(lat, x * 360 - 180),
    zoom: zoom - 1,
  ).view(_size.width, _size.height);
}

MapFrame _camera(double zoom, MapView view) => MapFrame(
  zoom: zoom,
  origin: ui.Offset.zero,
  size: _size,
  rotation: 0,
  devicePixelRatio: 1,
  view: view,
);

/// Paints one frame of [sources].
void _paintOnce(
  LabelEngine labels,
  List<List<LabelCandidate>> sources, {
  MapView? view,
}) {
  final recorder = ui.PictureRecorder();
  labels.paint(
    ui.Canvas(recorder),
    _camera(_zoom, view ?? _flat()),
    sources: sources,
    sourcesKey: 1,
    background: 0xFFFFFFFF,
    dt: 1,
    rasterBudgetMicros: 1000000,
    zooming: false,
  );
  recorder.endRecording().dispose();
}

Future<Set<String>> _settle(
  LabelEngine labels,
  List<List<LabelCandidate>> sources, {
  MapView? view,
}) async {
  for (var frame = 0; frame < 8; frame++) {
    _paintOnce(labels, sources, view: view);
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  return labels.shownKeys;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('of two labels in one place the one ranked first shows', () async {
    final shown = await _settle(_engine(), [
      [
        _place('late', 'Second', 200, 200, 9),
        _place('early', 'First', 200, 200, 1),
        _place('apart', 'Elsewhere', 60, 340, 5),
      ],
    ]);
    expect(shown, {'early', 'apart'});
  });

  test(
    "a marker's name shows, and a map label under the marker steps aside",
    () async {
      final home = MarkerName(0, 'Home', _homeArea);
      final labels = _engine()..obstacles = [_homeArea];
      final shown = await _settle(labels, [
        [home],
        [_place('under', 'Covered', 200, 200, 1)],
      ]);
      expect(shown, {home.key, 'under'});
    },
  );

  test(
    'text that may overlap stays in its place on a map with markers',
    () async {
      final sheet = StyleSheet.compile({
        'version': 8,
        'sources': {
          'places': {'type': 'vector', 'url': 'https://example.org/planet'},
        },
        'layers': [
          {
            'id': 'counts',
            'type': 'symbol',
            'source': 'places',
            'source-layer': 'place',
            'layout': {
              'text-field': ['get', 'name'],
              'text-size': 14,
              'text-overlap': 'always',
            },
          },
        ],
      });
      final labels = _engine()
        ..symbols = sheet.symbols
        ..obstacles = [_homeArea];
      final counts = [
        for (var i = 0; i < 10; i++) _place('count $i', '$i', 60, 340, i),
      ];
      final shown = await _settle(labels, [counts]);
      expect(shown, {for (final c in counts) c.key});
    },
  );

  test('markers cut down while their names are being placed leave no name '
      'reading past them', () async {
    LabelObstacle at(int i) => (
      x: (20 + i % 60 * 6) / _world,
      y: (20 + i ~/ 60 * 6) / _world,
      width: 4,
      height: 4,
      shiftX: 0,
      shiftY: 0,
    );
    List<LabelCandidate> names(int count) => [
      for (var i = 0; i < count; i++) MarkerName(i, 'Station $i', at(i)),
    ];
    final labels = _engine()
      ..obstacles = [for (var i = 0; i < 3000; i++) at(i)];
    _paintOnce(labels, [names(3000)]);
    labels.obstacles = [for (var i = 0; i < 6; i++) at(i)];
    _paintOnce(labels, [names(6)]);
    final shown = await _settle(labels, [names(6)]);
    expect(shown, isNotEmpty);
    expect(shown.difference({for (final c in names(6)) c.key}), isEmpty);
  });

  test("a marker's name asks the style's glyph server for nothing", () async {
    final asked = <String>[];
    final labels = _engine()
      ..useGlyphs(
        GlyphFonts([
          File('assets/fonts/Vazirmatn-Variable.ttf').readAsBytesSync(),
        ]),
      )
      ..useRanges(
        'https://example.org/{fontstack}/{range}.pbf',
        const VmapNetworkOptions(),
        () {},
        fetch: (url) async {
          asked.add(url);
          return null;
        },
      );
    final home = MarkerName(0, 'Home', _homeArea);
    final shown = await _settle(labels, [
      [home],
    ]);
    expect(shown, {home.key});
    expect(asked, isEmpty);
  });

  testWidgets('a name takes the style\'s glyphs once a range that failed can '
      'be had', (tester) async {
    final range = Uint8List.fromList([
      0x0A, 0x0A, // one stack of ten bytes
      0x1A, 0x08, // one glyph of eight
      0x08, 0x41, 0x18, 0x00, 0x20, 0x00, 0x38, 0x0A, // A, ten wide
    ]);
    var asked = 0, errors = 0;
    final sheet = StyleSheet.compile({
      'version': 8,
      'glyphs': 'https://example.org/{fontstack}/{range}.pbf',
      'sources': {
        'places': {'type': 'vector', 'url': 'https://example.org/planet'},
      },
      'layers': [
        {
          'id': 'names',
          'type': 'symbol',
          'source': 'places',
          'source-layer': 'place',
          'layout': {
            'text-field': ['get', 'name'],
            'text-font': ['Somewhere Sans'],
          },
        },
      ],
    });
    final labels = _engine()
      ..useGlyphs(
        GlyphFonts([
          File('assets/fonts/Vazirmatn-Variable.ttf').readAsBytesSync(),
        ]),
      )
      ..useRanges(
        'https://example.org/{fontstack}/{range}.pbf',
        const VmapNetworkOptions(),
        () {},
        onError: (_) => errors++,
        fetch: (_) async =>
            ++asked < 3 ? throw const HttpFailure(503, 'glyphs') : range,
      )
      ..symbols = sheet.symbols;
    final name = _place('a', 'AAA', 200, 200, 1);
    Future<void> settle(Duration step) async {
      for (var i = 0; i < 6; i++) {
        _paintOnce(labels, [
          [name],
        ]);
        await tester.pump(step);
      }
    }

    await settle(const Duration(milliseconds: 100));
    expect((asked, errors), (1, 1));
    expect(name.state!.sprite, isNot(isA<RangeSprite>()));

    await settle(const Duration(seconds: 2));
    expect((asked, errors), (3, 1));
    expect(labels.shownKeys, {'a'});
    expect(name.state!.sprite, isA<RangeSprite>());

    await settle(const Duration(minutes: 1));
    expect(asked, 3);
  });

  test('a name is written along a straight road', () async {
    final road = TileLabel(
      'road',
      BuiltLabel(
        1,
        1,
        'Long Road',
        0,
        0,
        Float32List.fromList([0, 2048, 4096, 2048]),
      ),
      0,
      0,
      400 / _world,
    );
    final shown = await _settle(_engine(), [
      [road],
    ]);
    expect(shown, {'road'});
  });

  test('streets side by side are all named when the style sets their '
      'padding', () async {
    // Two streets 24 pixels apart.
    TileLabel street(int layer, String name, double y) => TileLabel(
      name,
      BuiltLabel(
        layer,
        1,
        name,
        0,
        0,
        Float32List.fromList([0, y, tileExtent, y]),
      ),
      0,
      0,
      400 / _world,
    );
    Future<Set<String>> named(int layer) => _settle(_engine(), [
      [
        street(layer, 'First Street', 1925),
        street(layer, 'Second Street', 2171),
      ],
    ]);

    expect(await named(1), hasLength(1));
    expect(await named(2), {'First Street', 'Second Street'});
  });

  test(
    'a road drawn as an image is named on a flat view, not a tilted one',
    () async {
      TileLabel road() => TileLabel(
        'road',
        BuiltLabel(
          1,
          1,
          'Long Road',
          0,
          0,
          Float32List.fromList([0, 2048, 4096, 2048]),
        ),
        0,
        0,
        400 / _world,
      );
      MapView view(double pitch) {
        const x = 200 / _world, y = 200 / _world;
        final lat = math.atan(_sinh(math.pi * (1 - 2 * y))) * 180 / math.pi;
        return VmapCamera(
          center: LatLng(lat, x * 360 - 180),
          zoom: _zoom - 1,
          pitch: pitch,
        ).view(_size.width, _size.height);
      }

      expect(
        await _settle(_engine(), [
          [road()],
        ], view: view(0)),
        {'road'},
      );
      expect(
        await _settle(_engine(), [
          [road()],
        ], view: view(40)),
        isEmpty,
      );
    },
  );

  test('a label grows with the zoom between placements', () async {
    final sheet = StyleSheet.compile({
      'version': 8,
      'sources': {
        'places': {'type': 'vector', 'url': 'https://example.org/planet'},
      },
      'layers': [
        {
          'id': 'names',
          'type': 'symbol',
          'source': 'places',
          'source-layer': 'place',
          'layout': {
            'text-field': ['get', 'name'],
            'text-size': [
              'interpolate',
              ['linear'],
              ['zoom'],
              0,
              10,
              4,
              30,
            ],
          },
        },
      ],
    });
    final labels = LabelEngine(const VmapTextStyle())
      ..symbols = sheet.symbols
      ..zoomOffset = 0;
    final sources = [
      [
        TileLabel(
          'city',
          BuiltLabel(0, 1, 'City', 0, 0, null),
          200 / _world,
          200 / _world,
          1,
        ),
      ],
    ];
    await _settle(labels, sources);
    double scale() => labels.debugLabels(sheet).single['scale']! as double;
    void frame(double zoom) {
      final recorder = ui.PictureRecorder();
      labels.paint(
        ui.Canvas(recorder),
        _camera(zoom, _flat(zoom)),
        sources: sources,
        sourcesKey: 1,
        background: 0xFFFFFFFF,
        dt: 0.016,
        rasterBudgetMicros: 1000000,
        zooming: true,
      );
      recorder.endRecording().dispose();
    }

    frame(_zoom + 0.05);
    final placed = scale();
    frame(_zoom + 0.1);
    expect(scale() / placed, closeTo((10 + 5 * 1.1) / (10 + 5 * 1.05), 1e-6));
  });
}

double _sinh(double x) => (math.exp(x) - math.exp(-x)) / 2;
