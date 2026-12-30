import 'dart:async';
import 'dart:convert';
import 'dart:developer' show Service;
import 'dart:ffi' as ffi;
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:vmap/custom_layer.dart' show VmapCustomLayer;
import 'package:vmap/vmap.dart';
import 'package:vmap_scene/vmap_scene.dart';

import 'custom_layer.dart' show BoxLayer;
import 'traffic.dart';

part 'robust_more.dart';

/// Tries to break the map the ways an app and its users can, and tells of
/// every error and of the memory held after each round. Run by
/// tool/robust.sh, one kind of trouble to a process.
Future<void> main() async {
  final faults = <String, int>{};
  void fault(Object error, StackTrace? stack) {
    final text = '$error'.split('\n').take(3).join(' ');
    final times = faults[text] = (faults[text] ?? 0) + 1;
    if (times == 1) _say('FAULT $text\n$stack');
  }

  WidgetsFlutterBinding.ensureInitialized();
  FlutterError.onError = (d) => fault(d.exception, d.stack);
  PlatformDispatcher.instance.onError = (error, stack) {
    fault(error, stack);
    return true;
  };
  final test = _Test(_env('SEED', 1), fault);
  runApp(_App(test));
  try {
    await test.run(_asked('KIND') ?? 'moves');
  } catch (error, stack) {
    fault(error, stack);
  }
  for (final MapEntry(:key, :value) in test.told.entries) {
    _say('told $value times: $key');
  }
  final memory = test.memory;
  if (memory.length > 2) {
    // The first round fills caches that are kept on purpose.
    final half = memory.sublist(memory.length ~/ 2);
    _say(
      'memory_mb first ${memory.first} middle ${half.first} '
      'last ${memory.last} rounds ${memory.length}',
    );
  }
  _say('done faults ${faults.length}');
  exit(faults.isEmpty ? 0 : 1);
}

/// What an app on a phone is told as it is built, having no environment.
const _built = {
  'KIND': String.fromEnvironment('KIND'),
  'HILLS': String.fromEnvironment('HILLS'),
  'ROUNDS': String.fromEnvironment('ROUNDS'),
  'SEED': String.fromEnvironment('SEED'),
  'SERVER': String.fromEnvironment('SERVER'),
};

String? _asked(String name) => switch (_built[name] ?? '') {
  '' => Platform.environment[name],
  final given => given,
};

int _env(String name, int or) => int.tryParse(_asked(name) ?? '') ?? or;

String get _server => _asked('SERVER')!;

/// Android keeps what is printed in its log, and nothing of stdout.
void _say(String what) =>
    // ignore: avoid_print
    Platform.isAndroid ? print(what) : stdout.writeln(what);

const _places = [
  LatLng(36.191, 44.009),
  LatLng(40.706, -74.01),
  LatLng(45.98, 7.66),
  LatLng(48.858, 2.294),
  LatLng(30, 20),
  LatLng(0, 0),
  LatLng(-16.8, 179.99),
  LatLng(84.9, 10),
  LatLng(-84.9, -100),
];

/// Hands what was freed back to the system, so that only what is held counts.
final int Function(int) _trim = switch (ffi.DynamicLibrary.process()) {
  final libc when libc.providesSymbol('malloc_trim') =>
    libc.lookupFunction<ffi.Int Function(ffi.Size), int Function(int)>(
      'malloc_trim',
    ),
  _ => (_) => 0,
};

const _newYork = VmapCamera(
  center: LatLng(40.7069, -74.0113),
  zoom: 16.1,
  pitch: 68,
  bearing: 20,
);

class _Test extends ChangeNotifier {
  _Test(int seed, this.fault) : random = math.Random(seed);

  final math.Random random;
  final void Function(Object error, StackTrace? stack) fault;
  final more = _More();
  final rounds = _env('ROUNDS', 12);
  VmapController controller = VmapController(
    _asked('KIND') == 'first' ? _newYork : null,
  );
  Size size = const Size(700, 450);
  bool open = true, night = false, hills = false, data = false, own = false;
  int openings = 0;
  final told = <String, int>{};
  final memory = <int>[];

  VmapStyle get style => own
      ? VmapStyle.url('$_server/style/liberty/${more.changes}')
      : VmapStyle.builtIn(
          palette: night ? VmapPalette.dark : VmapPalette.light,
          tileJsonUrl: '$_server/planet',
          hills: hills
              ? VmapHills(tiles: '$_server/dem/{z}/{x}/{y}.png')
              : null,
        );

  late final points = [
    for (var i = 0; i < 2000; i++)
      LatLng(random.nextDouble() * 160 - 80, random.nextDouble() * 360 - 180),
  ];

  /// What no server or network can bring about: an error of the engine's own,
  /// told of a tile that then stays away.
  static final _own = RegExp(
    'Unsupported operation|Null check|NoSuchMethod|is not a subtype|'
    'LateInitialization|Stack Overflow|Infinity|NaN',
  );

  void error(VmapError e) {
    if (_own.hasMatch('${e.cause}')) {
      fault('told of ${e.kind}: ${e.cause}', null);
    }
    final text = '${e.kind}: ${e.cause}'
        .replaceAll(RegExp(r'https?://\S+'), '<url>')
        .replaceAll(RegExp(r'\d+'), 'n')
        .split('\n')
        .first;
    told[text] = (told[text] ?? 0) + 1;
  }

  void show([VoidCallback? change]) {
    change?.call();
    notifyListeners();
  }

  Future<void> wait(int ms) => Future.delayed(Duration(milliseconds: ms));

  /// How many seconds the map may take to come to rest. An emulator without a
  /// GPU draws a frame in some.
  static final patience = Platform.isAndroid ? 240 : 60;

  /// Waits until the map has nothing left to do. One that is not done after
  /// hundreds of frames never will be.

  Future<void> settle() async {
    await wait(300);
    final started = Stopwatch()..start();
    final before = controller.engine?.stats.timings.frames ?? 0;
    while (true) {
      await wait(100);
      final engine = controller.engine, s = engine?.stats;
      if (engine == null || s == null) continue;
      final seen = engine.styleLoaded && s.timings.frames > 0;
      if (seen && !s.busy && s.tilesLoading == 0 && s.resourcesLoading == 0) {
        return;
      }
      final frames = s.timings.frames - before;
      if (frames < 600 && started.elapsed.inSeconds < patience) continue;
      throw StateError(
        'never at rest at ${where(controller.camera)}, $frames frames in '
        '${started.elapsed.inSeconds} s: busy ${s.busy} preparing '
        '${s.preparing} tiles ${s.tilesLoading} resources '
        '${s.resourcesLoading}',
      );
    }
  }

  String where(VmapCamera c) =>
      '${c.center.latitude.toStringAsFixed(3)} '
      '${c.center.longitude.toStringAsFixed(3)} z ${c.zoom.toStringAsFixed(2)} '
      'p ${c.pitch.toStringAsFixed(1)} b ${c.bearing.toStringAsFixed(1)}';

  VmapCamera anywhere({double most = 19}) {
    final at = _places[random.nextInt(_places.length)];
    return VmapCamera(
      center: LatLng(
        (at.latitude + random.nextDouble() * .02).clamp(-85.0, 85.0),
        at.longitude + random.nextDouble() * .02,
      ),
      zoom: random.nextDouble() * most,
      pitch: random.nextBool() ? 0 : random.nextDouble() * 85,
      bearing: random.nextDouble() * 360,
      roll: random.nextInt(6) == 0 ? random.nextDouble() * 40 - 20 : 0,
    );
  }

  static const home = VmapCamera(
    center: LatLng(48.858, 2.294),
    zoom: 14.5,
    pitch: 45,
  );

  /// Goes back to one view and notes the memory held there.
  Future<void> measure(int round) async {
    show(() {
      open = true;
      hills = false;
      more.reset(this);
    });
    await wait(100);
    await compare(round);
    controller.camera = home;
    await settle();
    controller.engine?.trimMemory();
    controller.camera = home.copyWith(zoom: home.zoom + .001);
    await settle();
    final dart = await _collect();
    controller.camera = home;
    await settle();
    _trim(0);
    final mb = ProcessInfo.currentRss >> 20;
    memory.add(mb);
    final s = controller.engine!.stats;
    _say(
      'round $round memory $mb MB, Dart $dart MB, tiles ${s.tilesCached} labels '
      '${s.labelStates}/${s.labelSprites} with ${controller.engine!.drawingWith.name}',
    );
  }

  /// Has Dart collect its garbage, which holds textures until then, and
  /// returns the MB its isolates hold after it.
  Future<int> _collect() async {
    final server = (await Service.getInfo()).serverUri;
    if (server == null) return 0;
    final client = HttpClient();
    Future<Map<String, Object?>> ask(String what) async {
      final answer = await (await client.getUrl(server.resolve(what))).close();
      final reply = jsonDecode(await utf8.decodeStream(answer)) as Map;
      return (reply['result'] as Map).cast();
    }

    // The isolates of a map share one heap.
    final main = ((await ask('getVM'))['isolates']! as List)
        .cast<Map<Object?, Object?>>()
        .firstWhere((i) => i['name'] == 'main');
    final id = Uri.encodeQueryComponent('${main['id']}');
    final held = await ask('getAllocationProfile?isolateId=$id&gc=true');
    final use = held['memoryUsage']! as Map;
    final bytes = (use['heapUsage'] as int) + (use['externalUsage'] as int);
    client.close();
    return bytes >> 20;
  }

  Future<void> run(String kind) async {
    if (kind == 'first') return first();
    await settle();
    await measure(0);
    for (var round = 1; round <= rounds; round++) {
      await switch (kind) {
        'moves' => moves(),
        'jumps' => jumps(),
        'fingers' => fingers(),
        'styles' => styles(),
        'pages' => pages(),
        'sizes' => sizes(),
        'sleep' => sleep(),
        'tiles' => tiles(round),
        'layers' => layers(),
        'words' => words(),
        'asks' => asks(),
        'shared' => shared(),
        'offline' => offline(),
        'mixed' => mixed(),
        _ => throw ArgumentError(kind),
      };
      await measure(round);
    }
  }

  /// Every view a style has, one after the other, for tool/vulkan.sh to tell
  /// which movements wait for a pipeline to be made. HILLS=off shows those on
  /// flat ground alone, HILLS=on those over hills.
  Future<void> first() async {
    const paris = VmapCamera(
      center: LatLng(48.8606, 2.3376),
      zoom: 15.6,
      pitch: 60,
    );
    const alps = VmapCamera(center: LatLng(46.2, 8.2), zoom: 3.6);
    Future<void> scene(String name, void Function() start) async {
      _say('SCENE $name');
      start();
      await settle();
      while (controller.engine?.stats.compiling ?? false) {
        await wait(100);
      }
      await settle();
      for (var before = -1; before != _frames;) {
        before = _frames;
        await wait(400);
      }
    }

    Future<void> move(String name, VmapCamera to) => scene(
      name,
      () => unawaited(
        controller.easeTo(to, duration: const Duration(seconds: 2)),
      ),
    );

    final only = _asked('HILLS');
    for (final raised in [if (only != 'on') false, if (only != 'off') true]) {
      final over = raised ? 'hills ' : '';
      await scene('${over}open', () {
        show(() => hills = raised);
        controller.camera = _newYork;
      });
      await move('${over}flat', _newYork.copyWith(pitch: 0));
      await move('${over}up', _newYork);
      await move('${over}turn', _newYork.copyWith(bearing: 110));
      await move('${over}out', _newYork.copyWith(zoom: 12, pitch: 0));
      await scene('${over}globe', () => controller.camera = alps);
      await scene('${over}city', () => controller.camera = paris);
      await move('${over}around', paris.copyWith(bearing: 90));
      await scene('${over}night', () => show(() => night = !night));
    }
  }

  int get _frames => controller.engine?.stats.timings.frames ?? 0;

  /// Flights and turns, each cut short by the next.
  Future<void> moves() async {
    show(() => hills = !hills);
    for (var i = 0; i < 6; i++) {
      final to = anywhere();
      unawaited(
        random.nextBool()
            ? controller.flyTo(to)
            : controller.easeTo(to, duration: const Duration(seconds: 1)),
      );
      await wait(300 + random.nextInt(1500));
    }
    controller.stop();
  }

  Future<void> jumps() async {
    show(() => hills = !hills);
    for (var i = 0; i < 40; i++) {
      controller.camera = anywhere(most: 22);
      await wait(16 + random.nextInt(250));
    }
  }

  final _clock = Stopwatch()..start();
  int _pointer = 0;

  void _touch(PointerEvent event) =>
      GestureBinding.instance.handlePointerEvent(event);

  /// Up to three fingers that land, move, leave and are taken away at any
  /// time, a wheel and a trackpad, over a map that jumps and flies meanwhile.
  Future<void> fingers() async {
    show(() => hills = !hills);
    controller.camera = anywhere();
    final down = <int, Offset>{};
    Offset inside() =>
        Offset(random.nextDouble() * 700, random.nextDouble() * 450);
    void leave(int pointer) {
      final at = down.remove(pointer)!;
      _touch(
        random.nextInt(8) == 0
            ? PointerCancelEvent(
                pointer: pointer,
                device: pointer,
                position: at,
                timeStamp: _clock.elapsed,
              )
            : PointerUpEvent(
                pointer: pointer,
                device: pointer,
                position: at,
                timeStamp: _clock.elapsed,
              ),
      );
    }

    var drift = Offset.zero;
    for (var i = 0; i < 500; i++) {
      final now = _clock.elapsed;
      final what = random.nextInt(100);
      if (what < 10 && down.length < 3) {
        final pointer = ++_pointer, at = inside();
        down[pointer] = at;
        _touch(
          PointerDownEvent(
            pointer: pointer,
            device: pointer,
            position: at,
            timeStamp: now,
          ),
        );
      } else if (what < 17 && down.isNotEmpty) {
        leave(down.keys.elementAt(random.nextInt(down.length)));
      } else if (what < 21) {
        _touch(
          PointerScrollEvent(
            position: inside(),
            scrollDelta: Offset(0, random.nextDouble() * 400 - 200),
            timeStamp: now,
          ),
        );
      } else if (what < 22) {
        await _pad(inside());
      } else if (what < 23) {
        controller.camera = anywhere(most: 22);
      } else if (what < 24) {
        unawaited(controller.flyTo(anywhere()));
      }
      if (random.nextInt(12) == 0) drift = (inside() - inside()) / 12;
      for (final MapEntry(key: pointer, value: at) in [...down.entries]) {
        final by =
            (pointer.isEven ? drift : -drift) + (inside() - inside()) / 200;
        down[pointer] = at + by;
        _touch(
          PointerMoveEvent(
            pointer: pointer,
            device: pointer,
            position: at + by,
            delta: by,
            timeStamp: now,
          ),
        );
      }
      await wait(random.nextInt(16));
    }
    [...down.keys].forEach(leave);
    controller.stop();
  }

  Future<void> _pad(Offset at) async {
    final pointer = ++_pointer;
    _touch(
      PointerPanZoomStartEvent(
        pointer: pointer,
        device: pointer,
        position: at,
        timeStamp: _clock.elapsed,
      ),
    );
    final pan = (at - const Offset(350, 225)) / 10;
    final grow = random.nextDouble() * .4 - .2, turn = random.nextDouble() - .5;
    for (var i = 1; i <= 10; i++) {
      await wait(8);
      _touch(
        PointerPanZoomUpdateEvent(
          pointer: pointer,
          device: pointer,
          position: at,
          pan: pan * i.toDouble(),
          panDelta: pan,
          scale: 1 + grow * i / 3,
          rotation: turn * i / 10,
          timeStamp: _clock.elapsed,
        ),
      );
    }
    _touch(
      PointerPanZoomEndEvent(
        pointer: pointer,
        device: pointer,
        position: at,
        timeStamp: _clock.elapsed,
      ),
    );
  }

  Future<void> styles() async {
    for (var i = 0; i < 12; i++) {
      show(() {
        switch (random.nextInt(4)) {
          case 0:
            hills = !hills;
          case 1:
            data = !data;
          case 2:
            own = !own;
          default:
            night = !night;
        }
      });
      if (i.isEven) controller.camera = anywhere();
      await wait(random.nextInt(900));
    }
    show(() => own = night = hills = data = false);
  }

  Future<void> pages() async {
    for (var i = 0; i < 10; i++) {
      show(() => open = false);
      await wait(random.nextInt(60));
      show(() {
        open = true;
        openings++;
        controller = VmapController();
      });
      await wait(random.nextInt(1200));
    }
  }

  Future<void> sizes() async {
    const sizes = [
      Size.zero,
      Size(1, 1),
      Size(1300, 0),
      Size(3, 900),
      Size(1300, 2),
      Size(1300, 900),
      Size(200, 200),
    ];
    for (var i = 0; i < 25; i++) {
      show(
        () => size = i % 3 == 0
            ? sizes[random.nextInt(sizes.length)]
            : Size(random.nextDouble() * 1300, random.nextDouble() * 900),
      );
      if (i % 4 == 0) controller.camera = anywhere();
      await wait(random.nextInt(200));
    }
    show(() => size = const Size(700, 450));
  }

  Future<void> sleep() async {
    for (var i = 0; i < 6; i++) {
      unawaited(controller.flyTo(anywhere()));
      await wait(random.nextInt(600));
      for (final state in ['inactive', 'hidden', 'paused']) {
        await _lifecycle(state);
      }
      if (random.nextBool()) await _system({'type': 'memoryPressure'});
      show(() => night = !night);
      await wait(random.nextInt(500));
      for (final state in ['hidden', 'inactive', 'resumed']) {
        await _lifecycle(state);
      }
      await wait(random.nextInt(600));
    }
  }

  Future<void> _lifecycle(String state) => _send(
    'flutter/lifecycle',
    const StringCodec().encodeMessage('AppLifecycleState.$state'),
  );

  Future<void> _system(Object message) =>
      _send('flutter/system', const JSONMessageCodec().encodeMessage(message));

  Future<void> _send(String channel, ByteData? data) {
    final done = Completer<void>();
    ui.channelBuffers.push(channel, data, (_) => done.complete());
    return done.future.timeout(const Duration(seconds: 1), onTimeout: () {});
  }

  static const _troubles = [
    'fail',
    'gone',
    'empty',
    'garbage',
    'flipped',
    'cut',
    'short',
    'hang',
  ];

  /// Makes a map afresh on a server that answers badly in one way, then
  /// well again.
  Future<void> tiles(int round) async {
    final trouble = _troubles[(round - 1) % _troubles.length];
    await _mode(trouble);
    show(() {
      hills = true;
      openings++;
      controller = VmapController();
    });
    for (var i = 0; i < 10; i++) {
      controller.camera = anywhere();
      await wait(200 + random.nextInt(900));
    }
    await _mode('well');
    _say('after $trouble');
    // A tile that could not be read is not asked for again for minutes.
    controller.engine?.reload();
    show(() => hills = false);
  }

  Future<void> _mode(String mode) async {
    final client = HttpClient();
    final answer = await (await client.getUrl(Uri.parse('$_server/mode/$mode')))
        .close();
    await answer.drain<void>();
    client.close();
  }
}

class _App extends StatelessWidget {
  const _App(this.test);

  final _Test test;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: test,
    builder: (context, _) => Directionality(
      textDirection: TextDirection.ltr,
      child: ColoredBox(
        color: const Color(0xFF808080),
        child: !test.open
            ? null
            : OverflowBox(
                alignment: Alignment.topLeft,
                minWidth: 0,
                minHeight: 0,
                maxWidth: double.infinity,
                maxHeight: double.infinity,
                child: SizedBox.fromSize(
                  size: test.size,
                  child: RepaintBoundary(
                    key: test.more.picture,
                    child: _Maps(test),
                  ),
                ),
              ),
      ),
    ),
  );
}
