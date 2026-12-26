import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/data/layer.dart' show layerJson;
import 'package:vmap/src/style/data.dart' show VmapDataDrawing;
import 'package:vmap/src/style/style_problems.dart';
import 'package:vmap/src/tiles/cluster.dart';
import 'package:vmap/src/tiles/geojson.dart';
import 'package:vmap/src/tiles/mvt.dart';
import 'package:vmap/vmap.dart';

const _document = <String, Object?>{
  'version': 8,
  'sources': <String, Object?>{},
  'layers': [
    {
      'id': 'land',
      'type': 'background',
      'paint': {'background-color': '#eeeeee'},
    },
  ],
};
const _erbil = LatLng(36.19, 44.01);
const _red = Color(0xFFFF0000), _blue = Color(0xFF0000FF);

class _Shop {
  _Shop(this.number, this.name, this.place, {this.beds});

  final int number;
  final String name;
  final LatLng place;
  final double? beds;
}

List<_Shop> _shops() => [
  _Shop(70, 'a', const LatLng(36.19, 44.01), beds: 2),
  _Shop(50, 'b', const LatLng(36.21, 44.03)),
  _Shop(60, 'c', const LatLng(36.17, 43.98), beds: 1.5),
];

VmapData _points(
  List<_Shop> shops, {
  List<VmapDataLayer> layers = const [VmapCircleLayer(radius: VmapValue(8))],
  Map<Object, Set<String>> states = const {},
  VmapClusters? clusters,
  void Function(_Shop shop, LatLng point)? onTap,
}) => VmapData.points(
  'shops',
  shops,
  at: (shop) => shop.place,
  idOf: (shop) => shop.number,
  properties: (shop) => {'name': shop.name, 'beds': shop.beds},
  layers: layers,
  states: states,
  clusters: clusters,
  onTap: onTap,
);

Object? _json(VmapData data) => switch (data.sources.values.single) {
  {'data': final Object? json} => json,
  _ => null,
};

/// Everything the tiles of [data] hold at zoom [z] around Erbil.
List<Object?> _tiles(Object? data, int z, {ClusterOptions? cluster}) {
  final tiles = GeoJsonTiles(data, cluster: cluster);
  final sink = GeometrySink();
  final out = <Object?>[];
  for (var x = 0; x < 1 << z; x++) {
    for (var y = 0; y < 1 << z; y++) {
      for (final layer in tiles.tile(z, x, y)) {
        for (final f in layer.features) {
          sink.clear();
          f.readGeometry(sink);
          out.add([
            x,
            y,
            f.type,
            f.allTags(layer),
            [...sink.coords],
          ]);
        }
      }
    }
  }
  return out;
}

Map<String, Object?> _feature(
  Object id,
  String type,
  Object coordinates, [
  Map<String, Object?> properties = const {},
]) => {
  'type': 'Feature',
  'id': id,
  'properties': properties,
  'geometry': {'type': type, 'coordinates': coordinates},
};

Map<String, Object?> _collection(List<Object?> features) => {
  'type': 'FeatureCollection',
  'features': features,
};

List<List<double>> _at(List<LatLng> places) => [
  for (final p in places) [p.longitude, p.latitude],
];

Widget _app(Widget map) => MediaQuery(
  data: const MediaQueryData(),
  child: Directionality(textDirection: TextDirection.ltr, child: map),
);

Vmap _map(
  VmapController controller,
  List<VmapData> data, {
  void Function(LatLng point)? onTap,
}) => Vmap(
  controller: controller,
  config: const VmapConfig(
    rendering: VmapRenderOptions(renderer: VmapRenderer.canvas),
  ),
  style: const VmapStyle.json(_document),
  data: data,
  onTap: onTap,
);

Future<void> _until(WidgetTester tester, bool Function() done) async {
  for (var i = 0; i < 100 && !done(); i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }
  expect(done(), isTrue, reason: 'timed out');
}

VmapController _controller() {
  final c = VmapController(const VmapCamera(center: _erbil, zoom: 12));
  addTearDown(c.dispose);
  return c;
}

void main() {
  group('features of the app\'s own objects cut into the same tiles as', () {
    test('GeoJSON points', () {
      final typed = _json(_points(_shops()));
      final json = _collection([
        for (final s in _shops())
          _feature(s.number, 'Point', _at([s.place]).single, {
            'name': s.name,
            'beds': ?s.beds,
          }),
      ]);
      for (final z in [0, 5]) {
        expect(_tiles(typed, z), _tiles(json, z));
        expect(_tiles(typed, z), hasLength(3));
      }
    });

    test('GeoJSON points in clusters', () {
      const sums = {
        'beds': [
          '+',
          ['get', 'beds'],
        ],
      };
      const cluster = ClusterOptions(properties: sums);
      final found = _tiles(_json(_points(_shops())), 3, cluster: cluster);
      final json = _collection([
        for (final s in _shops())
          _feature(s.number, 'Point', _at([s.place]).single, {
            'name': s.name,
            'beds': ?s.beds,
          }),
      ]);
      expect(found, _tiles(json, 3, cluster: cluster));
      expect(found, isNotEmpty);
    });

    test('GeoJSON lines', () {
      const ways = [
        [LatLng(36, 44), LatLng(36.5, 44.5), LatLng(37, 44)],
        [LatLng(10, -170), LatLng(12, 170)],
      ];
      final typed = VmapData.lines('ways', ways, along: (way) => way);
      final json = _collection([
        for (final (i, way) in ways.indexed)
          _feature(i, 'LineString', _at(way)),
      ]);
      expect(_tiles(_json(typed), 4), _tiles(json, 4));
      final path = VmapData.path('way', ways.first);
      expect(
        _tiles(_json(path), 4),
        _tiles(_collection([_feature(0, 'LineString', _at(ways.first))]), 4),
      );
    });

    test('GeoJSON areas, holes and all, wound either way', () {
      const outline = [
        LatLng(30, 40), LatLng(30, 50), LatLng(40, 50), LatLng(40, 40), //
      ];
      const hole = [LatLng(33, 43), LatLng(33, 46), LatLng(36, 46)];
      for (final (o, h) in [
        (outline, hole),
        (outline.reversed.toList(), hole.reversed.toList()),
      ]) {
        final typed = VmapData.areas(
          'land',
          [1, 2],
          outline: (_) => o,
          holes: (n) => [if (n == 1) h],
        );
        final json = _collection([
          _feature(0, 'Polygon', [
            _at([...o, o.first]),
            _at([...h, h.first]),
          ]),
          _feature(1, 'Polygon', [
            _at([...o, o.first]),
          ]),
        ]);
        expect(_tiles(_json(typed), 4), _tiles(json, 4));
        expect(_tiles(_json(typed), 4), isNotEmpty);
      }
    });
  });

  group('a typed layer is written as', () {
    Object? written(VmapDataLayer layer) =>
        layerJson(layer, id: 'mine', source: 'mine');

    test('plain values', () {
      expect(
        written(
          const VmapSymbolLayer(
            id: 'names',
            minZoom: 4,
            maxZoom: 9,
            filter: ['has', 'name'],
            visible: false,
            placement: VmapValue(VmapSymbolPlacement.lineCenter),
            iconOffset: VmapValue(Offset(1, -2)),
            iconTextFitPadding: VmapValue(EdgeInsets.fromLTRB(1, 2, 3, 4)),
            textField: VmapValue('Here'),
            textFont: VmapValue(['Noto Sans Bold']),
            textVariableAnchor: VmapValue([
              VmapAnchor.top,
              VmapAnchor.bottomLeft,
            ]),
            textVariableAnchorOffset: VmapValue([
              (VmapAnchor.left, Offset(1, 0)),
            ]),
            textColor: VmapValue(_red),
            textOptional: VmapValue(true),
          ),
        ),
        {
          'id': 'names',
          'type': 'symbol',
          'source': 'mine',
          'filter': ['has', 'name'],
          'minzoom': 4.0,
          'maxzoom': 9.0,
          'layout': {
            'symbol-placement': 'line-center',
            'icon-text-fit-padding': [2.0, 3.0, 4.0, 1.0],
            'icon-offset': [1.0, -2.0],
            'text-field': 'Here',
            'text-font': ['Noto Sans Bold'],
            'text-variable-anchor': ['top', 'bottom-left'],
            'text-variable-anchor-offset': [
              'left',
              [1.0, 0.0],
            ],
            'text-optional': true,
            'visibility': 'none',
          },
          'paint': {'text-color': 'rgba(255,0,0,1.0)'},
        },
      );
    });

    test('values that depend on the feature, its states and the zoom', () {
      const red = 'rgba(255,0,0,1.0)', blue = 'rgba(0,0,255,1.0)';
      expect(
        written(
          const VmapLineLayer(
            cap: VmapValue.match('kind', {
              'road': VmapLineCap.round,
            }, otherwise: VmapLineCap.butt),
            color: VmapValue.when('picked', yes: _red, no: _blue),
            width: VmapValue.zoom([(16, 8), (10, 2)]),
            opacity: VmapValue.scale('traffic', [(0, 0.2), (100, 1)]),
            offset: VmapValue.get('shift', otherwise: 1),
            dasharray: VmapValue.zoom([
              (5, [1, 2]),
              (9, [2, 2]),
            ]),
            blur: VmapValue.expression([
              '+',
              ['get', 'a'],
              1,
            ]),
          ),
        ),
        {
          'id': 'mine',
          'type': 'line',
          'source': 'mine',
          'layout': {
            'line-cap': [
              'match',
              ['get', 'kind'],
              'road',
              'round',
              'butt',
            ],
          },
          'paint': {
            'line-opacity': [
              'interpolate',
              ['linear'],
              [
                'to-number',
                ['get', 'traffic'],
              ],
              0.0,
              0.2,
              100.0,
              1.0,
            ],
            'line-color': [
              'case',
              [
                '==',
                ['feature-state', 'picked'],
                true,
              ],
              red,
              blue,
            ],
            'line-width': [
              'interpolate',
              ['linear'],
              ['zoom'],
              10.0,
              2.0,
              16.0,
              8.0,
            ],
            'line-offset': [
              'to-number',
              [
                'coalesce',
                ['get', 'shift'],
                1.0,
              ],
            ],
            'line-blur': [
              '+',
              ['get', 'a'],
              1,
            ],
            'line-dasharray': [
              'step',
              ['zoom'],
              [
                'literal',
                [1.0, 2.0],
              ],
              9.0,
              [
                'literal',
                [2.0, 2.0],
              ],
            ],
          },
        },
      );
    });

    test('warmth in colours of its own', () {
      expect(
        written(
          const VmapHeatmapLayer(color: [(0, Color(0x00000000)), (1, _red)]),
        ),
        containsPair('paint', {
          'heatmap-color': [
            'interpolate',
            ['linear'],
            ['heatmap-density'],
            0.0,
            'rgba(0,0,0,0.0)',
            1.0,
            'rgba(255,0,0,1.0)',
          ],
        }),
      );
    });

    test('names the style spec has', () {
      final all = [
        for (final layer in const <VmapDataLayer>[
          VmapCircleLayer(radius: VmapValue(1), pitchScale: VmapValue(.map)),
          VmapFillLayer(pattern: VmapValue('p'), antialias: VmapValue(true)),
          VmapExtrusionLayer(height: VmapValue(1), base: VmapValue(0)),
          VmapSymbolLayer(iconImage: VmapValue('p'), textSize: VmapValue(1)),
        ])
          layerJson(layer, id: layer.runtimeType.toString(), source: 's'),
      ];
      final data = VmapData.json(
        sources: const {
          's': {'type': 'geojson', 'data': 'u'},
        },
        layers: all,
      );
      expect(styleProblems(_document, [data], const []), isEmpty);
    });
  });

  group('data', () {
    test('says the same with new lists of the same, not of others', () {
      final shops = _shops();
      expect(_points(shops), _points(shops));
      expect(_points(shops).hashCode, _points(_shops()).hashCode);
      expect(_points(shops), _points(_shops()));
      expect(_points(shops), isNot(_points(_shops()..removeLast())));
      expect(
        _points(shops),
        isNot(_points(shops, layers: const [VmapCircleLayer()])),
      );
      expect(
        _points(shops),
        isNot(
          _points(
            shops,
            states: const {
              70: {'picked'},
            },
          ),
        ),
      );
    });

    test('equal to what is written as JSON', () {
      final typed = _points(_shops());
      final json = VmapData.json(sources: typed.sources, layers: typed.layers);
      expect(typed, json);
      expect(json, typed);
      expect(typed.hashCode, json.hashCode);
    });

    test('is not read again for a list that is the same', () {
      final shops = _shops();
      var read = 0;
      VmapData data(double radius) => VmapData.points(
        'shops',
        shops,
        at: (shop) {
          read++;
          return shop.place;
        },
        layers: [VmapCircleLayer(radius: VmapValue(radius))],
      );
      final engine = VmapEngine(
        style: const VmapStyle.json(_document),
        data: [data(1)],
      );
      addTearDown(engine.dispose);
      final source = engine.data.single.sources['shops'];
      engine
        ..data = [data(1)]
        ..data = [data(2)];
      expect(read, 3);
      expect(
        (engine.data.single.sources['shops']! as Map)['data'],
        same((source! as Map)['data']),
      );
    });

    test('of clusters keeps their layers apart from the points', () {
      final data = _points(
        _shops(),
        clusters: const VmapClusters(
          radius: 40,
          sums: {
            'beds': [
              '+',
              ['get', 'beds'],
            ],
          },
          layers: [
            VmapCircleLayer(filter: ['>', 'point_count', 5]),
          ],
        ),
      );
      expect(
        [for (final l in data.layers) l['id']],
        ['shops', 'shops-clusters'],
      );
      expect(data.layers.first['filter'], [
        '!',
        ['has', 'point_count'],
      ]);
      expect(data.layers.last['filter'], [
        'all',
        ['has', 'point_count'],
        ['>', 'point_count', 5],
      ]);
      expect(data.sources['shops'], containsPair('clusterRadius', 40));
    });

    test('says what it was asked that it cannot do', () {
      List<String> problems(VmapData data) => [
        for (final p in styleProblems(_document, [data], const []))
          '${p.layer}: ${p.cause}',
      ];
      expect(problems(_points(_shops())), isEmpty);
      expect(
        problems(
          _points(
            _shops(),
            layers: const [
              VmapSymbolLayer(
                textSize: VmapValue.when('picked', yes: 20, no: 10),
              ),
            ],
          ),
        ),
        [contains('text-size cannot change with a state')],
      );
      expect(
        problems(
          VmapData.points('p', [
            1,
            2,
          ], at: (n) => LatLng(n == 1 ? double.nan : 0, 0)),
        ),
        [contains('1 of its 2 items')],
      );
      final numbers = [1, 2];
      VmapData lost() => VmapData.points(
        'p',
        numbers,
        at: (n) => LatLng(n == 1 ? double.nan : 0, 0),
      );
      final before = lost();
      problems(before);
      expect(problems(lost()..follows(before)), [contains('1 of its 2 items')]);
      expect(
        problems(VmapData.geoJson('g', const {'a': 1}, layers: const [])),
        [contains('not GeoJSON')],
      );
    });
  });

  testWidgets('a tap gives the app its own object, which a state colours', (
    tester,
  ) async {
    final c = _controller();
    final heard = <Object?>[];
    final shops = _shops();
    Widget map(Map<Object, Set<String>> states) => _app(
      _map(c, [
        _points(
          shops,
          states: states,
          layers: const [
            VmapCircleLayer(
              radius: VmapValue(9),
              color: VmapValue.when('picked', yes: _red, no: _blue),
            ),
          ],
          onTap: (shop, _) => heard.add(shop),
        ),
      ], onTap: (_) => heard.add('map')),
    );
    await tester.pumpWidget(map(const {}));
    await _until(tester, () => c.engine!.stats.tilesDrawn > 0);
    await tester.tapAt(c.toScreen(shops[0].place)!);
    await _until(tester, () => heard.isNotEmpty);
    await tester.tapAt(const Offset(20, 20));
    await _until(tester, () => heard.length > 1);
    expect(heard, [shops[0], 'map']);

    Future<Color?> middle() async {
      final image = await tester.runAsync(
        () => captureImage(tester.element(find.byType(RepaintBoundary).first)),
      );
      final bytes = await tester.runAsync(() => image!.toByteData());
      final at = c.toScreen(shops[0].place)!;
      final i = (at.dy.round() * image!.width + at.dx.round()) * 4;
      return Color.fromARGB(
        255,
        bytes!.getUint8(i),
        bytes.getUint8(i + 1),
        bytes.getUint8(i + 2),
      );
    }

    expect(await middle(), _blue);
    await tester.pumpWidget(
      map(const {
        70: {'picked'},
      }),
    );
    await tester.pump();
    expect(await middle(), _red);
  });

  testWidgets('a tap on a cluster zooms to where it comes apart', (
    tester,
  ) async {
    final c = _controller()..camera = const VmapCamera(center: _erbil, zoom: 8);
    LatLng? centre;
    await tester.pumpWidget(
      _app(
        _map(c, [
          _points(
            _shops(),
            clusters: VmapClusters(
              onTap: (cluster, _) => centre = cluster.geometry.single.single,
            ),
          ),
        ]),
      ),
    );
    await _until(tester, () => c.engine!.stats.tilesDrawn > 0);
    await tester.tapAt(c.toScreen(_erbil)!);
    await _until(tester, () => c.camera.zoom > 8 && !c.isMoving);
    expect(c.camera.center.latitude, closeTo(centre!.latitude, 1e-6));
    expect(c.camera.zoom, greaterThan(8.9));
  });
}
