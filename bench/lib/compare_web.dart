import 'dart:convert';
import 'dart:js_interop';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:vmap/vmap.dart';
import 'package:web/web.dart' as web;

/// vmap's half of web/compare.html: a map that takes its style and camera
/// from the page's address, follows the camera the page posts to it, and
/// posts its own camera back when someone moves it. With `globe=1` the
/// style is drawn as a globe, as the page asks MapLibre to. With
/// `builtin=light` or `dark` it is vmap's own style, its tiles from the
/// page's server, and with `hills=1` its hills. With `buttons=1` Flutter's
/// own buttons lie over the map, as an app's do. `labels=off` leaves the
/// labels out, and `effects=full` keeps the shadows on a slow GPU.
///
/// What goes wrong is told as an error in the page's console, which a release
/// build of Flutter otherwise only prints.
Future<void> main() async {
  FlutterError.onError = (details) =>
      _fault('${details.exception}\n${details.stack}');
  final q = Uri.base.queryParameters;
  double param(String key, double fallback) =>
      double.tryParse(q[key] ?? '') ?? fallback;
  final url = q['style'] ?? 'https://tiles.openfreemap.org/styles/liberty';
  var style = VmapStyle.url(url);
  if (q['builtin'] case final palette?) {
    final server = Uri.base.origin;
    style = VmapStyle.builtIn(
      palette: palette == 'dark' ? VmapPalette.dark : VmapPalette.light,
      tileJsonUrl: '$server/planet',
      hills: q['hills'] == '1'
          ? VmapHills(tiles: '$server/dem/{z}/{x}/{y}.png')
          : null,
    );
  }
  if (q['globe'] == '1') {
    final response = await web.window.fetch(url.toJS).toDart;
    final text = (await response.text().toDart).toDart;
    final document = jsonDecode(text) as Map<String, Object?>;
    style = VmapStyle.json({
      ...document,
      'projection': {'type': 'globe'},
    });
  }
  runApp(
    _CompareMap(
      style: style,
      workers: int.tryParse(q['workers'] ?? ''),
      labels: q['labels'] != 'off',
      effects: q['effects'] == 'full' ? VmapEffects.full : VmapEffects.auto,
      labelStats: q['labels'] == 'stats',
      frameLog: q['frames'] == 'log',
      farBuildings: q['far'] != '0',
      buttons: q['buttons'] == '1',
      camera: VmapCamera(
        center: LatLng(param('lat', 36.1912), param('lng', 44.0092)),
        zoom: param('zoom', 14),
        bearing: param('bearing', 0),
        pitch: param('pitch', 0),
      ),
    ),
  );
}

void _fault(String what) => web.console.error(what.toJS);

class _CompareMap extends StatefulWidget {
  const _CompareMap({
    required this.style,
    required this.camera,
    this.workers,
    this.labels = true,
    this.effects = VmapEffects.auto,
    this.labelStats = false,
    this.frameLog = false,
    this.farBuildings = true,
    this.buttons = false,
  });

  /// Whether buttons lie over the map.
  final bool buttons;

  /// Off with `far=0` in the address, to draw buildings as far as MapLibre
  /// does.
  final bool farBuildings;

  final bool labels;
  final VmapEffects effects;

  /// Whether to count labels that blink, shown, hidden and shown again
  /// within a second, for the page to read.
  final bool labelStats;

  /// Whether to log what each frame drew and still waited for, in the
  /// page's console, with the time since the page opened.
  final bool frameLog;

  final VmapStyle style;

  /// Tile workers per source, from the address, to compare pool sizes.
  final int? workers;
  final VmapCamera camera;

  @override
  State<_CompareMap> createState() => _CompareMapState();
}

class _CompareMapState extends State<_CompareMap> {
  late final VmapController _controller = VmapController(widget.camera);
  late final JSFunction _onMessage = _received.toJS;

  /// Set while a camera from the page is applied, so it is not echoed.
  bool _following = false;

  @override
  void initState() {
    super.initState();
    web.window.addEventListener('message', _onMessage);
    if (widget.frameLog) {
      SchedulerBinding.instance.addPersistentFrameCallback(_logFrame);
    }
    if (widget.labelStats) {
      SchedulerBinding.instance.scheduleFrameCallback(_countLabels);
    }
  }

  @override
  void dispose() {
    web.window.removeEventListener('message', _onMessage);
    _controller.dispose();
    super.dispose();
  }

  int _framesLogged = 0;

  void _logFrame(Duration _) {
    final stats = _controller.engine?.stats;
    final t = stats?.timings;
    if (t == null || t.frames == _framesLogged) return;
    _framesLogged = t.frames;
    web.console.log(
      '${web.window.performance.now().round()} frame ${t.frames} '
              'tiles ${stats!.tilesDrawn} loading ${stats.tilesLoading} '
              'resources ${stats.resourcesLoading} labels ${stats.labelStates} '
              'preparing ${stats.preparing} busy ${stats.busy}'
          .toJS,
    );
  }

  final Map<String, (bool, int, int)> _seen = {};
  int _blinks = 0, _hides = 0;

  void _countLabels(Duration _) {
    if (!mounted) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    final shownNow = <String>{};
    for (final l in _controller.engine?.debugLabels() ?? const []) {
      if (l['text_shown'] != true && l['icon_shown'] != true) continue;
      final x = ((l['x']! as num) * 4096).round();
      final y = ((l['y']! as num) * 4096).round();
      shownNow.add('${l['layer']}|${l['text']}|$x|$y');
    }
    for (final key in {..._seen.keys, ...shownNow}) {
      final (was, hiddenAt, _) = _seen[key] ?? (false, 0, 0);
      final shown = shownNow.contains(key);
      if (was && !shown) {
        _hides++;
        _seen[key] = (false, now, 0);
      } else if (!was && shown) {
        if (hiddenAt > 0 && now - hiddenAt < 1000) _blinks++;
        _seen[key] = (true, 0, 0);
      }
    }
    SchedulerBinding.instance.scheduleFrameCallback(_countLabels);
  }

  void _received(web.MessageEvent event) {
    final data = event.data.dartify();
    if (data is Map && data['type'] == 'labelstats?') {
      web.window.postMessage(
        {'type': 'labelstats', 'blinks': _blinks, 'hides': _hides}.jsify(),
        '*'.toJS,
      );
      return;
    }
    if (data is Map && data['type'] == 'stats?') {
      final stats = _controller.engine?.stats;
      final t = stats?.timings;
      web.window.parent?.postMessage(
        {
          'type': 'stats',
          'frames': t?.frames ?? 0,
          'paintMicros': t?.paintMicros ?? 0,
          'maxPaintMicros': t?.maxPaintMicros ?? 0,
          'paintsOver4ms': t?.paintsOver4ms ?? 0,
          'paintsOver8ms': t?.paintsOver8ms ?? 0,
          'labelMicros': t?.labelMicros ?? 0,
          'placeMicros': t?.placeMicros ?? 0,
          'drawCalls': stats?.drawCalls ?? 0,
          'tilesDrawn': stats?.tilesDrawn ?? 0,
          'fallbackTiles': stats?.fallbackTiles ?? 0,
          'tilesCached': stats?.tilesCached ?? 0,
          'labelStates': stats?.labelStates ?? 0,
          'labelSprites': stats?.labelSprites ?? 0,
          'gpuFramesReused': stats?.gpuFramesReused ?? 0,
          'slow': [...?t?.slowPaints],
        }.jsify(),
        '*'.toJS,
      );
      if (data['reset'] == true) stats?.resetTimers();
      return;
    }
    if (data is! Map || data['type'] != 'camera' || !_embedded) return;
    if (event.source != web.window.parent) return;
    double field(String key) => (data[key] as num).toDouble();
    _following = true;
    _controller.camera = VmapCamera(
      center: LatLng(field('lat'), field('lng')),
      zoom: field('zoom'),
      bearing: field('bearing'),
      pitch: field('pitch'),
    );
    _following = false;
  }

  /// Tells the page when the map reached a milestone, for timing.
  void _mark(String what) => web.window.parent?.postMessage(
    {'type': what, 'at': web.window.performance.now()}.jsify(),
    '*'.toJS,
  );

  /// Whether the page is inside compare.html, which keeps the two maps on
  /// one camera. Alone, its parent is itself, and its own camera coming
  /// back would stop every animation.
  bool get _embedded => web.window.parent != web.window;

  void _moved(VmapCamera camera) {
    if (_following || !_embedded) return;
    web.window.parent?.postMessage(
      {
        'type': 'camera',
        'lat': camera.center.latitude,
        'lng': camera.center.longitude,
        'zoom': camera.zoom,
        'bearing': camera.bearing,
        'pitch': camera.pitch,
      }.jsify(),
      '*'.toJS,
    );
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    home: Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          Vmap(
            style: widget.style,
            maxPitch: 85,
            labels: VmapLabelOptions(visible: widget.labels),
            rendering: VmapRenderOptions(
              farBuildings: widget.farBuildings,
              effects: widget.effects,
            ),
            network: widget.workers == null
                ? const VmapNetworkOptions()
                : VmapNetworkOptions(workers: widget.workers!),
            controller: _controller,
            onCameraMove: _moved,
            onStyleLoaded: () => _mark('style'),
            onIdle: () => _mark('idle'),
            onError: (error) => _fault('$error'),
          ),
          if (widget.buttons) const _Buttons(),
        ],
      ),
    ),
  );
}

/// Buttons in the corners, dark so a frame without them shows.
class _Buttons extends StatelessWidget {
  const _Buttons();

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      for (final at in const [Alignment.topLeft, Alignment.topRight])
        Align(
          alignment: at,
          child: Container(
            margin: const EdgeInsets.all(16),
            width: 120,
            height: 48,
            decoration: BoxDecoration(
              color: const Color(0xFFC00040),
              borderRadius: BorderRadius.circular(24),
            ),
          ),
        ),
    ],
  );
}
