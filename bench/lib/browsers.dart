import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vmap/custom_layer.dart' show VmapCustomLayer;
import 'package:vmap/vmap.dart';
import 'package:vmap_scene/vmap_scene.dart';
import 'package:web/web.dart' as web;

import 'custom_layer.dart' show BoxLayer;
import 'traffic.dart';

/// The page tool/browsers.sh opens in every browser: one scene at a time,
/// named in the address as `?scene=..`, which holds still once drawn. What
/// happens in it is told through `vmapAsk`, called from the page.
void main() {
  FlutterError.onError = (d) => _fault('${d.exception}\n${d.stack}');
  PlatformDispatcher.instance.onError = (error, stack) {
    _fault('$error\n$stack');
    return true;
  };
  _ask = ((JSString what) => jsonEncode(_answer(what.toDart)).toJS).toJS;
  runApp(const MaterialApp(debugShowCheckedModeBanner: false, home: _Scenes()));
}

@JS('vmapAsk')
external set _ask(JSFunction ask);

final _faults = <String>[];
final _taps = <String>[];
int _idles = 0;
VmapController? _live;
_ScenesState? _scenes;

void _fault(String what) {
  _faults.add(what);
  web.console.error(what.toJS);
}

Object? _answer(String what) {
  switch (what) {
    case 'open':
      _scenes?.show(true);
    case 'close':
      _scenes?.show(false);
    case 'pages':
      return VmapOffline.supported;
    case 'shop':
      final at = _live?.toScreen(_shop);
      return at == null ? null : [at.dx, at.dy];
    case 'state':
      final camera = _live?.camera;
      final stats = _live?.engine?.stats;
      return {
        'idles': _idles,
        'faults': _faults,
        'taps': _taps,
        'frames': stats?.timings.frames,
        'busy': stats?.busy,
        'loading': stats?.tilesLoading,
        if (camera != null)
          'camera': [
            camera.center.latitude,
            camera.center.longitude,
            camera.zoom,
            camera.pitch,
            camera.bearing,
          ],
      };
  }
  return null;
}

/// The shop in the middle of the data, whose place on the screen a tap needs.
const _shop = LatLng(36.19, 44.01);

const _paris = VmapCamera(
  center: LatLng(48.8627, 2.3358),
  zoom: 16.3,
  pitch: 60,
  bearing: 20,
);
const _views = {
  'flat': VmapCamera(center: LatLng(36.1912, 44.0092), zoom: 14.5),
  'tilted': VmapCamera(
    center: LatLng(40.7063, -74.0113),
    zoom: 15.6,
    pitch: 62,
    bearing: 30,
  ),
  'hills': VmapCamera(
    center: LatLng(45.9763, 7.6586),
    zoom: 12.6,
    pitch: 63,
    bearing: 222,
  ),
  'globe': VmapCamera(center: LatLng(30, 20), zoom: 1.7),
  'data': VmapCamera(center: LatLng(36.19, 44.01), zoom: 11),
};

class _Scenes extends StatefulWidget {
  const _Scenes();

  @override
  State<_Scenes> createState() => _ScenesState();
}

class _ScenesState extends State<_Scenes> {
  bool _open = true;

  @override
  void initState() {
    super.initState();
    _scenes = this;
  }

  void show(bool open) => setState(() => _open = open);

  @override
  Widget build(BuildContext context) {
    final query = Uri.base.queryParameters;
    final scene = query['scene'] ?? 'flat', night = query['night'] == '1';
    if (!_open) return const ColoredBox(color: Color(0xFF202020));
    if (scene != 'two') return _Scene(scene, night: night);
    return Row(
      children: [
        for (final each in const ['flat', 'tilted'])
          Expanded(child: _Scene(each, night: night)),
      ],
    );
  }
}

class _Scene extends StatefulWidget {
  const _Scene(this.name, {required this.night});

  final String name;
  final bool night;

  @override
  State<_Scene> createState() => _SceneState();
}

class _SceneState extends State<_Scene> {
  late final _controller = VmapController(_views[widget.name] ?? _paris);
  late final List<VmapCustomLayer> _layers = switch (widget.name) {
    'box' => [BoxLayer(const AlwaysStoppedAnimation(0.1))],
    'moving' => (Traffic(_paris, 300)..drive(0)).layers,
    'models' => [VmapModelLayer(_car, places: _cars)],
    _ => const [],
  };

  static final _car = VmapModel.from(() async {
    final response = await web.window.fetch('car.glb'.toJS).toDart;
    return (await response.arrayBuffer().toDart).toDart.asUint8List();
  }, name: 'car.glb');

  static final _cars = [
    for (var i = 0; i < 12; i++)
      VmapModelPlace(
        LatLng(48.863215 - i * 0.000112, 2.333749 + i * 0.000373),
        heading: 116,
        scale: 4,
      ),
  ];

  @override
  void initState() {
    super.initState();
    _live = _controller;
  }

  @override
  void dispose() {
    if (identical(_live, _controller)) _live = null;
    _controller.dispose();
    super.dispose();
  }

  VmapStyle get _style {
    final server = Uri.base.origin;
    final palette = widget.night ? VmapPalette.dark : VmapPalette.light;
    return VmapStyle.builtIn(
      palette: palette,
      tileJsonUrl: '$server/planet',
      hills: widget.name == 'hills'
          ? VmapHills(tiles: '$server/dem/{z}/{x}/{y}.png')
          : null,
    );
  }

  late final _data = [
    if (widget.name == 'data') ...[
      VmapData.points(
        'shops',
        _shops,
        at: (shop) => shop.place,
        clusters: const VmapClusters(),
        onTap: (shop, _) => _taps.add('data ${shop.name}'),
      ),
    ],
  ];

  static final _shops = _someShops();

  static List<({String name, LatLng place})> _someShops() {
    final random = math.Random(7);
    return [
      (name: 'middle', place: _shop),
      for (var i = 0; i < 300; i++)
        (
          name: 'Shop $i',
          place: LatLng(
            36.14 + random.nextDouble() * 0.1,
            43.95 + random.nextDouble() * 0.12,
          ),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Vmap(
        controller: _controller,
        style: _style,
        limits: const VmapLimits(maxPitch: 85),
        customLayers: _layers,
        data: _data,
        onTap: (_) => _taps.add('map'),
        onFeatureTap: (f, _) => _taps.add('feature ${f.sourceLayer}'),
        onLongPress: (_) => _taps.add('long'),
        onIdle: () => _idles++,
        onError: (error) => _fault('$error'),
      ),
      if (widget.name == 'controls') ...[
        VmapUserLocation(_controller, positions: _here),
        PositionedDirectional(
          top: 12,
          end: 12,
          child: VmapCompass(_controller),
        ),
        PositionedDirectional(
          bottom: 12,
          start: 12,
          child: VmapScaleBar(_controller),
        ),
      ],
    ],
  );

  static final _here = Stream.value(
    const VmapPosition(LatLng(48.8627, 2.3358), accuracy: 30, heading: 45),
  ).asBroadcastStream();
}
