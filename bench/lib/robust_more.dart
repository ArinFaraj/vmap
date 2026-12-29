part of 'robust.dart';

/// What the app around the map has, beside what [_Test] changes itself.
class _More {
  final picture = GlobalKey();
  final references = <String, Uint8List>{};

  String changes = 'globe';
  Set<String> layers = {};
  Set<String> data = {};
  Map<Object, Set<String>> states = const {};
  List<LatLng>? points;
  List<LatLng> path = const [];

  Locale? locale;
  double text = 1;
  bool bold = false, contrast = false, still = false;
  TextDirection direction = TextDirection.ltr;
  VmapLabelOptions labels = const VmapLabelOptions();
  VmapTextStyle textStyle = const VmapTextStyle();
  VmapPins? pins;
  List<VmapStyleEdit> edits = const [];

  bool controls = false, second = false;
  VmapEngine? engine;
  VmapCache? cache;
  final here = StreamController<VmapPosition>.broadcast();
  VmapController other = VmapController(_Test.home);

  late final traffic = Traffic(_Test.home, 300)..drive(0);
  late final box = BoxLayer(const AlwaysStoppedAnimation(.1));
  late final models = VmapModelLayer(
    VmapModel.from(() async {
      final client = HttpClient();
      final uri = Uri.parse('$_server/car.glb');
      final answer = await (await client.getUrl(uri)).close();
      final bytes = await consolidateHttpClientResponseBytes(answer);
      client.close();
      return bytes;
    }, name: 'car.glb'),
  );

  late final layerList = <String, VmapCustomLayer>{
    'route': traffic.route,
    'fleet': traffic.fleet,
    'box': box,
    'models': models,
  };

  /// Puts back all that shows, so that a map looks as it did at first.
  void reset(_Test test) {
    test
      ..night = false
      ..own = false
      ..data = false
      ..size = const Size(700, 450);
    changes = 'globe';
    layers = {};
    data = {};
    states = const {};
    locale = null;
    text = 1;
    bold = contrast = still = controls = second = false;
    direction = TextDirection.ltr;
    labels = const VmapLabelOptions();
    textStyle = const VmapTextStyle();
    pins = null;
    edits = const [];
    cache = null;
  }
}

const _looks = {
  'city': _Test.home,
  'globe': VmapCamera(center: LatLng(30, 20), zoom: 1.7),
  'hills': VmapCamera(
    center: LatLng(45.98, 7.66),
    zoom: 12.4,
    pitch: 70,
    bearing: 200,
  ),
  'street': VmapCamera(
    center: LatLng(40.706, -74.01),
    zoom: 16,
    pitch: 80,
    bearing: 30,
  ),
  'flat': VmapCamera(center: LatLng(36.191, 44.009), zoom: 14),
};

const _colors = VmapValue<Color>.when(
  'picked',
  yes: Color(0xFFE03050),
  no: Color(0xFF2060E0),
);

extension _Trouble on _Test {
  bool get _coin => random.nextBool();
  T _any<T>(List<T> of) => of[random.nextInt(of.length)];

  /// Compares what the map shows with what a map just made showed at first. A
  /// map that differs is made afresh: when that one shows the right picture,
  /// the old one was left in a wrong state. Which names fit depends on the
  /// order they came in, so most views are compared without.
  Future<void> compare(int round) async {
    if (Platform.environment['COMPARE'] == 'off') return;
    for (final MapEntry(key: name, value: camera) in _looks.entries) {
      if (round > 0 && name != 'city' && _coin) continue;
      // An emulator draws it in four seconds a frame.
      if (Platform.isAndroid && name == 'street') continue;
      final named = name == 'city';
      final most = named ? .015 : .002;
      show(() {
        hills = name == 'hills';
        more.labels = VmapLabelOptions(visible: named);
      });
      controller.camera = camera;
      await settle();
      final seen = await _picture();
      final right = more.references[name];
      if (right == null) {
        more.references[name] = seen;
        await _save('$name-0', seen);
        continue;
      }
      final off = _differing(seen, right);
      _say('round $round $name differs in ${_percent(off)}');
      if (off < most) continue;
      await wait(1500);
      await settle();
      final later = await _picture();
      final still = _differing(later, right);
      await _save('$name-$round-soon', seen);
      await _save('$name-$round', later);
      await _afresh(camera);
      final again = await _picture();
      final fresh = _differing(again, right);
      await _save('$name-$round-fresh', again);
      _say(
        '  after a wait ${_percent(still)}, made afresh ${_percent(fresh)}, '
        'in ${_where(later, right)}',
      );
      if (still >= most && fresh < most) {
        fault('the picture of $name stayed wrong', StackTrace.empty);
      }
    }
    show(() {
      hills = false;
      more.labels = const VmapLabelOptions();
    });
  }

  String _percent(double part) => '${(part * 100).toStringAsFixed(2)}%';

  Future<void> _afresh(VmapCamera camera) async {
    show(() {
      openings++;
      controller = VmapController(camera);
    });
    await settle();
  }

  Future<Uint8List> _picture() async {
    final boundary =
        more.picture.currentContext!.findRenderObject()!
            as RenderRepaintBoundary;
    final image = await boundary.toImage();
    final bytes = await image.toByteData();
    image.dispose();
    return bytes!.buffer.asUint8List();
  }

  double _differing(Uint8List a, Uint8List b) {
    if (a.length != b.length) return 1;
    var off = 0;
    for (var i = 0; i < a.length; i += 4) {
      if ((a[i] - b[i]).abs() > 24 ||
          (a[i + 1] - b[i + 1]).abs() > 24 ||
          (a[i + 2] - b[i + 2]).abs() > 24) {
        off++;
      }
    }
    return off * 4 / a.length;
  }

  /// The part of the picture that differs, as left, top, right and bottom.
  List<int> _where(Uint8List a, Uint8List b) {
    var (left, top, right, bottom) = (700, 450, 0, 0);
    for (var i = 0; i < a.length; i += 4) {
      if ((a[i] - b[i]).abs() < 25 && (a[i + 2] - b[i + 2]).abs() < 25) {
        continue;
      }
      final x = i ~/ 4 % 700, y = i ~/ 2800;
      left = math.min(left, x);
      right = math.max(right, x);
      top = math.min(top, y);
      bottom = math.max(bottom, y);
    }
    return [left, top, right, bottom];
  }

  Future<void> _save(String name, Uint8List pixels) async {
    final out = Platform.environment['PICTURES'];
    if (out == null) return;
    final buffer = await ui.ImmutableBuffer.fromUint8List(pixels);
    final codec = await ui.ImageDescriptor.raw(
      buffer,
      width: 700,
      height: 450,
      pixelFormat: ui.PixelFormat.rgba8888,
    ).instantiateCodec();
    final image = (await codec.getNextFrame()).image;
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    File('$out/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
  }

  void _wander() {
    final near = _coin;
    final to = near
        ? _Test.home.copyWith(
            zoom: 12 + random.nextDouble() * 6,
            pitch: random.nextDouble() * 85,
            bearing: random.nextDouble() * 360,
          )
        : anywhere();
    switch (random.nextInt(3)) {
      case 0:
        controller.camera = to;
      case 1:
        unawaited(controller.flyTo(to));
      default:
        unawaited(
          controller.easeTo(to, duration: const Duration(milliseconds: 700)),
        );
    }
  }

  void _toggle(Set<String> what, List<String> of) {
    final one = _any(of);
    what.contains(one) ? what.remove(one) : what.add(one);
  }

  LatLng _near() => LatLng(
    48.858 + (random.nextDouble() - .5) * .04,
    2.294 + (random.nextDouble() - .5) * .06,
  );

  void _changeLayers() {
    final m = more;
    switch (random.nextInt(10)) {
      case 0 || 1:
        m.layers = {...m.layers};
        _toggle(m.layers, [...m.layerList.keys]);
      case 2 || 3:
        m.data = {...m.data};
        _toggle(m.data, ['points', 'clusters', 'lines', 'areas', 'json']);
      case 4:
        m.points = [for (var i = 0; i < random.nextInt(900); i++) _near()];
      case 5:
        m.path = [for (var i = 0; i < random.nextInt(60); i++) _near()];
      case 6:
        m.states = {
          for (var i = 0; i < 20; i++) random.nextInt(900): {'picked'},
        };
      case 7:
        m.traffic
          ..tell(200)
          ..drive(random.nextDouble());
        m.traffic.route.setPath([for (var i = 0; i < 40; i++) _near()]);
      case 8:
        m.models.places = [
          for (var i = 0; i < random.nextInt(40); i++)
            VmapModelPlace(
              _near(),
              heading: random.nextDouble() * 360,
              scale: 1 + random.nextDouble() * 9,
            ),
        ];
      default:
        m.traffic.fleet.clear();
        for (var i = 0; i < random.nextInt(200); i++) {
          m.traffic.fleet.move(i, _near());
        }
    }
  }

  /// Layers and data of the app's own that come, change and go over hills, the
  /// globe and flat ground.
  Future<void> layers() async {
    show(() => hills = _coin);
    for (var i = 0; i < 25; i++) {
      show(_changeLayers);
      if (random.nextInt(3) == 0) _wander();
      if (random.nextInt(9) == 0) show(() => hills = !hills);
      if (random.nextInt(9) == 0) show(() => own = !own);
      await wait(random.nextInt(400));
    }
  }

  void _changeWords() {
    final m = more;
    switch (random.nextInt(10)) {
      case 0 || 1:
        m.locale = _any(const [
          null,
          Locale('en'),
          Locale('ckb'),
          Locale('ar'),
          Locale('fa'),
          Locale('ja'),
          Locale('he'),
          Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
        ]);
      case 2:
        m.text = _any(const [.5, 1, 1.3, 2, 4]);
      case 3:
        m.bold = !m.bold;
      case 4:
        m.contrast = !m.contrast;
      case 5:
        m.direction = _any(TextDirection.values);
      case 6:
        m.labels = VmapLabelOptions(
          visible: random.nextInt(3) > 0,
          curved: _coin,
          crossSourceCollisions: _coin,
        );
      case 7:
        m.pins = _coin ? null : VmapPins(size: 10 + random.nextDouble() * 30);
      case 8:
        m.textStyle = VmapTextStyle(
          fontFamily: _any(const [null, 'Vazirmatn', 'GoogleSansFlex']),
          scale: .5 + random.nextDouble() * 2,
        );
      default:
        m.controls = !m.controls;
    }
  }

  /// The app's language, text size and look of its names swapped while the
  /// map moves.
  Future<void> words() async {
    for (var i = 0; i < 25; i++) {
      show(_changeWords);
      if (random.nextInt(3) == 0) _wander();
      if (random.nextInt(9) == 0) show(() => hills = !hills);
      more.here.add(VmapPosition(_near(), accuracy: 30, heading: 45));
      await wait(random.nextInt(400));
    }
  }

  Future<void> _ask() async {
    final c = controller, engine = c.engine;
    switch (random.nextInt(12)) {
      case 0 || 1:
        final found = await c.featuresAt(_near(), radius: 20);
        for (final f in found.where((f) => f.properties['cluster'] == true)) {
          final id = f.properties['cluster_id']! as int;
          await c.clusterExpansionZoom(f.source, id);
          await c.clusterLeaves(f.source, id);
          await c.clusterChildren(f.source, id);
        }
      case 2:
        final a = _near(), b = _near();
        await c.featuresIn(
          VmapBounds(
            LatLng(
              math.min(a.latitude, b.latitude),
              math.min(a.longitude, b.longitude),
            ),
            LatLng(
              math.max(a.latitude, b.latitude),
              math.max(a.longitude, b.longitude),
            ),
          ),
        );
      case 3:
        engine?.reload();
      case 4:
        engine?.retry();
      case 5:
        engine?.trimMemory();
      case 6:
        engine?.fontsChanged();
      case 7:
        for (var i = 0; i < 50; i++) {
          final at = Offset(
            random.nextDouble() * 900 - 100,
            random.nextDouble() * 650 - 100,
          );
          final ground = c.toLatLng(at);
          if (ground != null) c.toScreen(ground);
        }
      case 8:
        await c.fitBounds(
          const VmapBounds(LatLng(48.84, 2.25), LatLng(48.88, 2.35)),
          padding: const EdgeInsets.all(40),
          duration: _coin ? const Duration(milliseconds: 300) : null,
        );
      case 9:
        final place = ValueNotifier(_near());
        final turn = ValueNotifier<double>(0);
        unawaited(c.follow(place, bearing: _coin ? turn : null));
        for (var i = 0; i < 10; i++) {
          await wait(30);
          place.value = _near();
          turn.value += 20;
        }
        c.stop();
      case 10:
        engine?.showCollisionBoxes = true;
        await wait(200);
        c.engine?.showCollisionBoxes = false;
      default:
        _wander();
    }
  }

  /// Questions and orders of an app at any time, also to a map that is being
  /// closed.
  Future<void> asks() async {
    show(() => more.data = {'clusters', 'points'});
    for (var i = 0; i < 25; i++) {
      unawaited(
        _ask().catchError((Object e, StackTrace s) => fault('asked: $e', s)),
      );
      if (random.nextInt(8) == 0) {
        show(() {
          openings++;
          controller = VmapController(_Test.home);
        });
      }
      await wait(random.nextInt(300));
    }
    await wait(500);
  }

  /// Two maps at once, and an engine of the app's own that goes from one map
  /// to the next.
  Future<void> shared() async {
    final engine = VmapEngine(
      style: style,
      config: const VmapConfig(
        rendering: VmapRenderOptions(effects: VmapEffects.full),
      ),
    )..onError = error;
    for (var i = 0; i < 15; i++) {
      show(() {
        switch (random.nextInt(4)) {
          case 0 || 1:
            more.engine = more.engine == null ? engine : null;
          case 2:
            more.second = !more.second;
          default:
            openings++;
            controller = VmapController(anywhere());
        }
      });
      _wander();
      if (more.second) {
        more.other.camera = anywhere();
      }
      if (random.nextInt(4) == 0) show(() => night = !night);
      await wait(random.nextInt(700));
    }
    show(() {
      more.engine = null;
      more.second = false;
    });
    await wait(100);
    engine.dispose();
  }

  /// Regions downloaded, stopped and deleted, and the cache cleared, while a
  /// map draws from the same folder.
  Future<void> offline() async {
    final folder = Directory.systemTemp.createTempSync('vmap_robust');
    show(
      () =>
          more.cache = VmapCache(folder.path, maxBytes: _coin ? 2 << 20 : null),
    );
    final offline = VmapOffline(VmapConfig(cache: more.cache));
    final running = <StreamSubscription<VmapRegionProgress>>[];
    for (var i = 0; i < 12; i++) {
      final name = 'region ${random.nextInt(3)}';
      switch (random.nextInt(6)) {
        case 0 || 1 || 2:
          running.add(
            offline
                .download(
                  VmapRegion(
                    name: name,
                    bounds: const VmapBounds(
                      LatLng(48.85, 2.28),
                      LatLng(48.866, 2.31),
                    ),
                    maxZoom: 14,
                    style: style,
                  ),
                  refresh: _coin,
                )
                .listen(
                  (_) {},
                  onError: (Object e) => error(
                    e is VmapError ? e : VmapError(VmapErrorKind.tiles, e),
                  ),
                ),
          );
        case 3:
          if (running.isNotEmpty) unawaited(_any(running).cancel());
        case 4:
          unawaited(
            offline
                .delete(name)
                .catchError((Object e, StackTrace s) => fault('delete: $e', s)),
          );
        default:
          unawaited(controller.engine?.clearCache());
      }
      _wander();
      await offline.regions();
      await wait(random.nextInt(600));
    }
    for (final r in running) {
      await r.cancel();
    }
    show(() => more.cache = null);
    await wait(300);
    folder.deleteSync(recursive: true);
  }

  /// A little of everything, in any order.
  Future<void> mixed() async {
    for (var i = 0; i < 40; i++) {
      switch (random.nextInt(12)) {
        case 0 || 1 || 2:
          show(_changeLayers);
        case 3 || 4:
          show(_changeWords);
        case 5:
          unawaited(
            _ask().catchError(
              (Object e, StackTrace s) => fault('asked: $e', s),
            ),
          );
        case 6:
          show(() => night = !night);
        case 7:
          show(() => hills = !hills);
        case 8:
          show(() {
            own = !own;
            more.changes = _any(const [
              'globe',
              'globe,sky',
              'terrain,sky',
              'globe,terrain',
              'shadeabove',
              'nobuildings',
            ]);
          });
        case 9:
          show(
            () => size = Size(
              random.nextDouble() * 1300,
              random.nextDouble() * 900,
            ),
          );
        case 10:
          for (final state in ['inactive', 'hidden', 'paused']) {
            await _lifecycle(state);
          }
          await wait(random.nextInt(300));
          for (final state in ['hidden', 'inactive', 'resumed']) {
            await _lifecycle(state);
          }
        default:
          _wander();
      }
      await wait(random.nextInt(400));
    }
  }
}

class _Maps extends StatelessWidget {
  const _Maps(this.test);

  final _Test test;

  List<VmapData> get _data {
    final m = test.more, points = m.points ?? test.points;
    return [
      if (test.data) VmapData.points<LatLng>('points', points, at: (p) => p),
      if (m.data.contains('points'))
        VmapData.points<LatLng>(
          'own points',
          points,
          at: (p) => p,
          states: m.states,
          layers: const [VmapCircleLayer(color: _colors)],
          onTap: (_, _) {},
        ),
      if (m.data.contains('clusters'))
        VmapData.points<LatLng>(
          'own clusters',
          points,
          at: (p) => p,
          clusters: const VmapClusters(),
        ),
      if (m.data.contains('lines') && m.path.length > 1)
        VmapData.path('own line', m.path),
      if (m.data.contains('areas') && m.path.length > 2)
        VmapData.areas<List<LatLng>>('own area', [m.path], outline: (p) => p),
      if (m.data.contains('json'))
        VmapData.json(
          sources: {
            'own json': {
              'type': 'geojson',
              'data': {
                'type': 'Feature',
                'properties': <String, Object?>{},
                'geometry': {
                  'type': 'Polygon',
                  'coordinates': [
                    for (var i = 0; i + 3 < m.path.length && i < 4; i += 4)
                      [
                        for (final p in [
                          ...m.path.sublist(i, i + 3),
                          m.path[i],
                        ])
                          [p.longitude, p.latitude],
                      ],
                  ],
                },
              },
            },
          },
          layers: const [
            {
              'id': 'own json',
              'type': 'fill-extrusion',
              'source': 'own json',
              'paint': {
                'fill-extrusion-height': 120,
                'fill-extrusion-color': '#c04080',
                'fill-extrusion-opacity': .7,
              },
            },
          ],
        ),
    ];
  }

  Widget _map(
    VmapController controller,
    Key key, {
    VmapEngine? engine,
    bool plain = false,
  }) {
    final m = test.more;
    return Vmap(
      key: key,
      controller: controller,
      engine: engine,
      style: plain
          ? VmapStyle.builtIn(tileJsonUrl: '$_server/planet')
          : test.style,
      initialCamera: _Test.home,
      limits: const VmapLimits(maxPitch: 85),
      onError: test.error,
      labels: m.labels,
      textStyle: m.textStyle,
      pins: m.pins,
      config: VmapConfig(
        cache: m.cache,
        rendering: const VmapRenderOptions(effects: VmapEffects.full),
      ),
      customLayers: [
        if (!plain)
          for (final name in m.layers) m.layerList[name]!,
      ],
      markers: [
        for (final (i, p) in _places.indexed)
          VmapMarker(
            point: p,
            name: 'Place $i',
            child: const ColoredBox(color: Color(0xFFE03050)),
          ),
      ],
      data: plain ? const [] : _data,
    );
  }

  @override
  Widget build(BuildContext context) {
    final m = test.more, c = test.controller;
    Widget shown = _map(c, ValueKey(test.openings), engine: m.engine);
    if (m.controls) {
      shown = Stack(
        children: [
          shown,
          VmapUserLocation(c, positions: m.here.stream),
          Align(alignment: Alignment.topRight, child: VmapCompass(c)),
          Align(alignment: Alignment.bottomLeft, child: VmapScaleBar(c)),
          if (test.size.height > 100)
            Align(alignment: Alignment.centerRight, child: VmapZoomButtons(c)),
        ],
      );
    }
    if (m.second) {
      shown = Row(
        children: [
          Expanded(child: shown),
          Expanded(child: _map(m.other, const ValueKey('other'), plain: true)),
        ],
      );
    }
    shown = Directionality(
      textDirection: m.direction,
      child: MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(m.text),
          boldText: m.bold,
          highContrast: m.contrast,
        ),
        child: shown,
      ),
    );
    return Localizations(
      locale: m.locale ?? const Locale('en'),
      delegates: const [DefaultWidgetsLocalizations.delegate],
      child: shown,
    );
  }
}
