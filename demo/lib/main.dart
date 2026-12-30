import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:math' as math;
import 'dart:ui_web' as ui_web;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vmap/vmap.dart';

import 'controls.dart';
import 'looks.dart';
import 'places.dart';
import 'quakes.dart';

void main() {
  // Lets Chrome take the path Safari takes, to compare the two.
  if (_asked['engine'] == 'webkit') {
    ui_web.browser.debugBrowserEngineOverride = ui_web.BrowserEngine.webkit;
  }
  runApp(const DemoApp());
}

final _asked = Uri.base.queryParameters;

/// Pixels the map draws for each point at most. A phone's screen has three or
/// more, over twice the work of two for a difference hard to see.
final _sharpest = double.tryParse(_asked['ratio'] ?? '') ?? 2;

T? _named<T extends Enum>(List<T> values, String? name) =>
    values.where((v) => v.name == name).firstOrNull;

class DemoApp extends StatefulWidget {
  const DemoApp({super.key});

  @override
  State<DemoApp> createState() => _DemoAppState();
}

class _DemoAppState extends State<DemoApp> {
  late Look _look =
      _named(Look.values, _asked['look']) ??
      (WidgetsBinding.instance.platformDispatcher.platformBrightness ==
              Brightness.dark
          ? Look.night
          : Look.day);

  ThemeData _theme(Brightness brightness) => ThemeData(
    brightness: brightness,
    fontFamily: 'Inter',
    colorScheme: ColorScheme.fromSeed(
      seedColor: const Color(0xFF3B6FE0),
      brightness: brightness,
    ),
  );

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'vmap',
    debugShowCheckedModeBanner: false,
    theme: _theme(_look.dark ? Brightness.dark : Brightness.light),
    themeAnimationDuration: Duration.zero,
    home: DemoPage(look: _look, onLook: (look) => setState(() => _look = look)),
  );
}

class DemoPage extends StatefulWidget {
  const DemoPage({required this.look, required this.onLook, super.key});

  final Look look;
  final ValueChanged<Look> onLook;

  @override
  State<DemoPage> createState() => _DemoPageState();
}

class _DemoPageState extends State<DemoPage> {
  final _controller = VmapController();
  late Place _at = places.firstWhere(
    (p) => p.id == _asked['place'],
    orElse: () => places.first,
  );
  late bool _hills = _at.hills;
  late Quakes _quakes = _at.quakes;
  Map<String, Object?>? _quakeData;
  String _language = 'Local';
  bool _panel = false;
  Size _size = Size.zero;

  /// Counts the flights, so one that was replaced does not turn at its end.
  int _flight = 0;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_key);
    if (_quakes != Quakes.none) unawaited(_showQuakes(_quakes));
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_key);
    _controller.dispose();
    super.dispose();
  }

  Future<void> _showQuakes(Quakes shown) async {
    setState(() => _quakes = shown);
    if (shown == Quakes.none || _quakeData != null) return;
    final data = await loadQuakes();
    if (mounted) setState(() => _quakeData = data);
  }

  bool _key(KeyEvent event) {
    final place = int.tryParse(event.character ?? '') ?? 0;
    if (event is! KeyDownEvent || place < 1 || place > places.length) {
      return false;
    }
    unawaited(_go(places[place - 1]));
    return true;
  }

  EdgeInsets get _padding => EdgeInsets.only(bottom: _narrow ? 130 : 60);

  bool get _narrow => _size.width < wideFrom;

  Future<void> _go(Place place) async {
    final flight = ++_flight;
    setState(() {
      _at = place;
      _hills = place.hills;
    });
    unawaited(_showQuakes(place.quakes));
    final arrived = await _controller.flyTo(place.cameraIn(_size, _padding));
    if (arrived && mounted && flight == _flight) _turn(place);
  }

  void _turn(Place place) {
    if (place.turn == 0 || _asked.containsKey('still')) return;
    if (MediaQuery.disableAnimationsOf(context)) return;
    final camera = _controller.camera;
    unawaited(
      _controller.easeTo(
        camera.copyWith(bearing: camera.bearing + place.turn),
        duration: const Duration(seconds: 10),
        curve: Curves.easeInOutSine,
      ),
    );
  }

  void _tilt() => _controller.easeTo(
    _controller.camera.copyWith(pitch: _controller.camera.pitch > 10 ? 0 : 60),
    duration: const Duration(milliseconds: 700),
  );

  bool _ready = false;

  /// Lets the page's start screen go: once the first view is whole, or soon
  /// after the style is there on a slow network.
  void _show() {
    if (_ready) return;
    _ready = true;
    globalContext.callMethod('vmapShown'.toJS);
  }

  void _open(String address) =>
      globalContext.callMethod('open'.toJS, address.toJS, '_blank'.toJS);

  Widget _map(BuildContext context) {
    final media = MediaQuery.of(context);
    final quakes = _quakeData;
    return MediaQuery(
      data: media.copyWith(
        devicePixelRatio: math.min(media.devicePixelRatio, _sharpest),
      ),
      child: Vmap(
        controller: _controller,
        initialCamera: _at.cameraIn(_size, _padding),
        style: widget.look.style.copyWith(
          languages: languages[_language],
          hills: _hills ? const VmapHills() : null,
        ),
        config: const VmapConfig(
          rendering: VmapRenderOptions(keepOverview: true),
        ),
        limits: const VmapLimits(maxPitch: 80),
        data: [
          if (quakes != null && _quakes != Quakes.none)
            quakeData(_quakes, quakes),
        ],
        onError: (error) => debugPrint('vmap: $error'),
        onStyleLoaded: () =>
            Future.delayed(const Duration(milliseconds: 1500), _show),
        onIdle: _show,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ink = Tones.of(context);
    return Scaffold(
      backgroundColor: ink.ground,
      body: LayoutBuilder(
        builder: (context, box) {
          _size = box.biggest;
          final panel = _panel
              ? MapPanel(
                  key: const ValueKey('panel'),
                  look: widget.look,
                  language: _language,
                  quakes: _quakes,
                  onLook: widget.onLook,
                  onLanguage: (v) => setState(() => _language = v),
                  onQuakes: _showQuakes,
                  onOpen: _open,
                  onClose: () => setState(() => _panel = false),
                )
              : null;
          final card = PlacesCard(at: _at, onPick: _go);
          return Stack(
            fit: StackFit.expand,
            children: [
              _map(context),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 26),
                  child: Stack(
                    children: [
                      Align(
                        alignment: Alignment.topLeft,
                        child: _Brand(onTap: () => _open(links[1].$2)),
                      ),
                      Align(
                        alignment: Alignment.topRight,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            RoundButton(
                              label: 'Map settings',
                              icon: Icons.layers_outlined,
                              onTap: () => setState(() => _panel = !_panel),
                            ),
                            const SizedBox(height: 10),
                            RoundButton(
                              label: widget.look.dark ? 'Day' : 'Night',
                              icon: widget.look.dark
                                  ? Icons.light_mode_outlined
                                  : Icons.dark_mode_outlined,
                              onTap: () => widget.onLook(
                                widget.look.dark ? Look.day : Look.night,
                              ),
                            ),
                            const SizedBox(height: 10),
                            RoundButton(
                              label: 'Tilt the map',
                              text: '3D',
                              onTap: _tilt,
                            ),
                          ],
                        ),
                      ),
                      if (_narrow)
                        Align(
                          alignment: Alignment.bottomCenter,
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              maxHeight: box.maxHeight * 0.66,
                            ),
                            child: panel ?? card,
                          ),
                        )
                      else ...[
                        Align(
                          alignment: Alignment.bottomCenter,
                          child: IntrinsicWidth(child: card),
                        ),
                        if (panel != null)
                          Align(
                            alignment: Alignment.topRight,
                            child: Padding(
                              padding: const EdgeInsets.only(right: 58),
                              child: SizedBox(width: 360, child: panel),
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Brand extends StatelessWidget {
  const _Brand({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ink = Tones.of(context);
    return Surface(
      radius: 23,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 46,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'vmap',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.6,
                    color: ink.text,
                  ),
                ),
                const SizedBox(width: 9),
                Text(
                  'maps for Flutter',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    color: ink.soft,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
