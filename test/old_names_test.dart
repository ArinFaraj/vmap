// An app written for vmap 0.31, by its README: it has to build with nothing
// worse than notes on the old names until the release that drops them.
// ignore_for_file: deprecated_member_use_from_same_package

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vmap/engine_owner.dart';
import 'package:vmap/gestures.dart' show MapGestureRecognizer;
import 'package:vmap/src/options.dart' show VmapConfigNetwork;
import 'package:vmap/vmap.dart';

const erbil = LatLng(36.19, 44.01);
const citadel = LatLng(36.1911, 44.0092);
const liberty = 'https://tiles.openfreemap.org/styles/liberty';
const elevation =
    'https://s3.amazonaws.com/elevation-tiles-prod/terrarium/{z}/{x}/{y}.png';
final controller = VmapController();
final oldTown = VmapBounds.around(const [
  LatLng(36.186, 44.003),
  LatLng(36.196, 44.016),
]);
VmapFeature? picked;
void setState(VoidCallback f) => f();
void showCafe() {}
void openShop(Object? name) {}
void show(Object? message) => said.add(message);
final said = <Object?>[];

final map1 = Vmap(initialCamera: const VmapCamera(center: erbil, zoom: 14));

final map2 = Vmap(
  markers: [
    VmapMarker(
      point: citadel,
      name: 'Citadel',
      width: 32,
      height: 32,
      alignment: Alignment.topCenter,
      child: GestureDetector(
        onTap: showCafe,
        child: const Icon(Icons.location_on, size: 32),
      ),
    ),
  ],
);

Widget map3(Map<String, Object?> shops) => Vmap(
  controller: controller,
  overlay: VmapOverlay(
    sources: {
      'shops': {'type': 'geojson', 'data': shops, 'cluster': true},
    },
    layers: const [
      {
        'id': 'clusters',
        'type': 'circle',
        'source': 'shops',
        'filter': ['has', 'point_count'],
        'paint': {'circle-radius': 18, 'circle-color': '#E5484D'},
      },
      {
        'id': 'shops',
        'type': 'circle',
        'source': 'shops',
        'filter': [
          '!',
          ['has', 'point_count'],
        ],
        'paint': {'circle-radius': 8, 'circle-color': '#1A73E8'},
      },
    ],
  ),
  tappableLayers: const ['shops', 'clusters'],
  onFeatureTap: (feature, point) async {
    if (feature.properties['cluster'] != true) {
      return openShop(feature.properties['name']);
    }
    final zoom = await controller.clusterExpansionZoom(
      'shops',
      feature.properties['cluster_id'] as int,
    );
    await controller.easeTo(
      controller.camera.copyWith(center: point, zoom: zoom),
    );
  },
);

Widget map4(List<LatLng> path) => Vmap(
  overlay: VmapOverlay(
    sources: {
      'route': {
        'type': 'geojson',
        'data': {
          'type': 'LineString',
          'coordinates': [
            for (final p in path) [p.longitude, p.latitude],
          ],
        },
      },
    },
    layers: const [
      {
        'id': 'route',
        'type': 'line',
        'source': 'route',
        'layout': {'line-cap': 'round', 'line-join': 'round'},
        'paint': {'line-color': '#1A73E8', 'line-width': 5},
      },
    ],
  ),
);

Widget map5(VmapOverlay overlay) =>
    // The layer's paint, in the overlay:
    // 'circle-color': ['case', ['==', ['feature-state', 'picked'], true],
    //     '#E5484D', '#1A73E8']
    Vmap(
      overlay: overlay,
      onFeatureTap: (feature, point) => setState(() => picked = feature),
      featureStates: [
        if (picked != null)
          VmapFeatureState.of(picked!, const {'picked': true}),
      ],
    );

Future<void> map6() async {
  await controller.flyTo(controller.camera.copyWith(center: citadel, zoom: 16));
  await controller.fitBounds(oldTown, padding: const EdgeInsets.all(40));
  // Opening on an area: not possible before the first layout.
}

final map7 = Vmap(
  style: const VmapStyle.url(liberty, nameKeys: ['name:en', 'name']),
  styleEdits: const [
    VmapStyleEdit.paint('water', 'fill-color', '#2a6fdb'),
    VmapStyleEdit.visible('building', false),
  ],
);

final map8 = Vmap(
  maxPitch: 85,
  initialCamera: const VmapCamera(center: erbil, zoom: 12, pitch: 70),
  overlay: const VmapOverlay(
    sources: {
      'dem': {
        'type': 'raster-dem',
        'tiles': [elevation],
        'encoding': 'terrarium',
        'maxzoom': 15,
      },
    },
    terrain: {'source': 'dem', 'exaggeration': 1.5},
  ),
);

Future<void> map9(String directory) async {
  // The map must be on screen, with this controller, and its style loaded.
  final map = Vmap(
    controller: controller,
    network: VmapNetworkOptions(cacheDirectory: directory),
  );
  final result = await controller.downloadRegion(
    oldTown,
    minZoom: 10,
    maxZoom: 16,
    onProgress: (done, total) => show('$done of $total'),
  );
  if (result.failed > 0) show('${result.failed} tiles are missing');
  show(map);
}

final map10 = Vmap(
  loadingBuilder: (context) => const Center(child: CircularProgressIndicator()),
  onError: (error) => show('${error.kind} ${error.url}: ${error.cause}'),
  // A style that failed is not asked for again. The app has to:
  // controller.engine!.reload();
);

const _land = VmapStyle.json({
  'version': 8,
  'sources': <String, Object?>{},
  'layers': [
    {
      'id': 'land',
      'type': 'background',
      'paint': {'background-color': '#eeeeee'},
    },
  ],
});

const _canvas = VmapRenderOptions(renderer: VmapRenderer.canvas);

void main() {
  test('the old samples build', () {
    expect([map1, map2, map7, map8, map10], everyElement(isA<Vmap>()));
    expect([
      map3(const {}),
      map4(const [citadel]),
      map5(const VmapOverlay()),
    ], everyElement(isA<Vmap>()));
    expect([map6, map9], everyElement(isA<Function>()));
    expect([VmapEngineOwner, MapGestureRecognizer], hasLength(2));
  });

  testWidgets('the old names set what the new ones do', (tester) async {
    final controller = VmapController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Vmap(
          controller: controller,
          style: _land,
          rendering: _canvas,
          network: const VmapNetworkOptions(userAgent: 'app'),
          minZoom: 3,
          maxZoom: 9,
          maxPitch: 20,
          styleEdits: const [
            VmapStyleEdit.paint('land', 'background-color', '#ff0000'),
          ],
          overlay: const VmapOverlay(
            layers: [
              {
                'id': 'over',
                'type': 'background',
                'paint': {'background-opacity': 0},
              },
            ],
          ),
          loadingBuilder: (_) => const Text('loading'),
        ),
      ),
    );
    await tester.pump();
    final engine = controller.engine!;
    expect(engine.config.userAgent, 'app');
    expect(engine.config.rendering, _canvas);
    expect(engine.network, engine.config.network);
    expect(engine.rendering, _canvas);
    expect(engine.backgroundColor, const Color(0xFFFF0000));
    expect(engine.overlay!.layers, hasLength(1));
    await controller.flyTo(
      const VmapCamera(center: citadel, zoom: 12, pitch: 50),
      duration: Duration.zero,
    );
    expect(controller.camera.zoom, 9);
    expect(controller.camera.pitch, 20);
  });

  test('an engine made and changed by the old names is the same engine', () {
    final engine = VmapEngine(
      style: _land,
      rendering: _canvas,
      network: const VmapNetworkOptions(cacheDirectory: '/nowhere'),
      text: const VmapTextStyle(scale: 2),
      edits: const [VmapStyleEdit.paint('land', 'background-color', '#ff0000')],
    );
    addTearDown(engine.dispose);
    expect(engine.config.cache, const VmapCache('/nowhere', maxBytes: null));
    expect(engine.textStyle.scale, 2);
    engine
      ..text = const VmapTextStyle()
      ..edits = const []
      ..overlay = const VmapOverlay();
    expect(engine.textStyle, const VmapTextStyle());
    expect(engine.edits, isEmpty);
  });
}
