import 'dart:convert';
import 'dart:developer' as dev;
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:vmap/debug.dart';
import 'package:vmap/vmap.dart';

import 'gpu_counts.dart';

/// Told of every frame before it is drawn, with the camera of the view's first
/// and how far along the view's path the frame is, for what is drawn over the
/// map.
void Function(VmapEngine engine, VmapCamera from, double at)? beforeFrame;

/// Draws the fixed views offscreen, saves a picture of each, and counts what
/// a still and a moving frame ask of the GPU. Run by tool/fixed_views.sh,
/// which gives it a flutter_gpu that counts.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SizedBox.expand());
  final env = Platform.environment;
  final out = env['OUT']!;
  final config = jsonDecode(
    File(env['VIEWS']!).readAsStringSync(),
  ) as Map<String, Object?>;
  final wanted = (env['ONLY'] ?? '').split(',').where((n) => n.isNotEmpty);
  final results = <String, Object?>{};
  try {
    for (final json
        in (config['views']! as List).cast<Map<String, Object?>>()) {
      final view = _View(json);
      if (wanted.isNotEmpty && !wanted.any(view.name.startsWith)) continue;
      results[view.name] = await _Run(
        view,
        size: ui.Size(
          (config['width']! as num).toDouble(),
          (config['height']! as num).toDouble(),
        ),
        ratio: (config['pixelRatio']! as num).toDouble(),
        server: env['SERVER']!,
        out: out,
        frames: env['PICTURES_ONLY'] == 'true' ? 0 : config['frames']! as int,
      ).measure();
      File(
        '$out/results.json',
      ).writeAsStringSync(const JsonEncoder.withIndent('  ').convert(results));
      stdout.writeln('view ${view.name}');
    }
    exit(0);
  } catch (error, stack) {
    stdout.writeln('failed: $error\n$stack');
    exit(1);
  }
}

class _View {
  _View(Map<String, Object?> json)
    : name = json['name']! as String,
      builtIn = json['builtIn'] as String?,
      language = json['language'] as String?,
      changes = (json['style'] as List? ?? const []).join(','),
      zoom = (json['zoom']! as num).toDouble(),
      pitch = (json['pitch']! as num).toDouble(),
      bearing = (json['bearing']! as num).toDouble(),
      lat = (json['lat']! as num).toDouble(),
      lng = (json['lng']! as num).toDouble(),
      measured = json['measured'] != false;

  final String name, changes;

  /// The built in style, `light` or `dark`, instead of one by address.
  final String? builtIn;

  /// The language of the app, `ku` or `zh-Hant`; names are local without.
  final String? language;
  final double zoom, pitch, bearing, lat, lng;

  /// False for a view that is only there for its picture.
  final bool measured;

  /// The camera [t] of the way along the view's path.
  VmapCamera at(double t) {
    final scale = math.pow(2, zoom - 10);
    return VmapCamera(
      center: LatLng(lat + t * .02 / scale, lng + t * .03 / scale),
      zoom: zoom,
      bearing: bearing + t * 4,
      pitch: pitch,
    );
  }
}

class _Run {
  _Run(
    this.view, {
    required this.size,
    required this.ratio,
    required this.server,
    required this.out,
    required this.frames,
  });

  final _View view;
  final ui.Size size;
  final double ratio;
  final String server, out;
  final int frames;

  static const _heapFrames = 15;

  late final VmapEngine _engine =
      VmapEngine(
          style: switch (view.builtIn) {
            null => VmapStyle.url('$server/style/liberty/${view.changes}'),
            final name => VmapStyle.builtIn(
              palette: name == 'dark' ? VmapPalette.dark : VmapPalette.light,
              tileJsonUrl: '$server/planet',
              hills: view.changes.contains('hills')
                  ? VmapHills(
                      tiles: '$server/dem/{z}/{x}/{y}.png',
                      raised: !view.changes.contains('shaded'),
                    )
                  : null,
            ),
          },
          config: const VmapConfig(
            rendering: VmapRenderOptions(effects: VmapEffects.full),
          ),
        )
        ..locale = switch (view.language?.split('-')) {
          null => null,
          [final language, final script] => ui.Locale.fromSubtags(
            languageCode: language,
            scriptCode: script,
          ),
          [final language, ...] => ui.Locale(language),
          _ => null,
        }
        ..onError = (error) => _errors.add('$error');
  final List<String> _errors = [];
  ui.Image? _last;
  double _at = 0;
  int _tileBytes = 0;

  Future<Map<String, Object?>> measure() async {
    gpuCounts.clear();
    final clock = Stopwatch()..start();
    final settled = await _settle();
    if (!settled) {
      final s = _engine.stats;
      _errors.add(
        'not settled after 200 seconds: ${s.tilesLoading} tiles and '
        '${s.resourcesLoading} resources loading, busy ${s.busy}, '
        'preparing ${s.preparing}',
      );
    }
    if (_engine.drawingWith != VmapRenderer.gpu) {
      throw StateError('Flutter GPU is not on: $_errors');
    }
    final result = <String, Object?>{
      'settledMs': clock.elapsedMilliseconds,
      'load': Map.of(gpuCounts),
    };
    result['held'] = await _held();
    await _save(view.name);
    if (view.measured && frames > 0) {
      await _visitEnd();
      result['still'] = await _count(10, (_) => 0);
      result['moving'] = await _count(frames, (i) => (i + 1) / frames);
      result['heldMoving'] = await _held();
      result['heapBytes'] = await _heapPerFrame();
    }
    _sent();
    result['tiles'] = _engine.stats.tilesCached;
    result['tileBytes'] = _tileBytes;
    if (_errors.isNotEmpty) result['errors'] = {..._errors}.toList();
    _last?.dispose();
    _engine.dispose();
    return result;
  }

  /// Loads the tiles of the whole path, so that no count depends on when one
  /// arrives.
  Future<void> _visitEnd() async {
    for (final t in [1.0, 0.0]) {
      _at = t;
      if (!await _settle()) _errors.add('not settled at $t of the path');
    }
  }

  /// Starts the counts again, keeping the bytes of tiles sent so far: tiles
  /// are all the renderer flushes.
  void _sent() {
    _tileBytes += gpuCounts['flushedBytes'] ?? 0;
    gpuCounts.clear();
  }

  void _paint() {
    beforeFrame?.call(_engine, view.at(0), _at);
    final recorder = ui.PictureRecorder();
    _engine.paint(
      ui.Canvas(recorder)..scale(ratio),
      size,
      view.at(_at),
      devicePixelRatio: ratio,
    );
    final picture = recorder.endRecording();
    _last?.dispose();
    _last = picture.toImageSync(
      (size.width * ratio).round(),
      (size.height * ratio).round(),
    );
    picture.dispose();
  }

  /// Waits for the GPU to finish the last frame, so none is reused.
  Future<void> _finish() async {
    _engine.clock.stop();
    await _last!.toByteData();
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }

  /// Lets the map's own time go on by a frame at 60 a second of which
  /// [spent] has passed, so it fades and places labels as often as on a GPU
  /// that keeps up.
  Future<void> _nextFrame(int spent) async {
    _engine.clock.start();
    final rest = Stopwatch()..start();
    await Future<void>.delayed(
      Duration(microseconds: math.max(0, 15500 - spent)),
    );
    while (rest.elapsedMicroseconds < 16667 - spent) {}
  }

  /// Draws until six frames in a row have nothing left to load or fade.
  Future<bool> _settle() async {
    final clock = Stopwatch()..start();
    var calm = 0;
    while (calm < 6) {
      if (clock.elapsed > const Duration(seconds: 200)) return false;
      _paint();
      await _finish();
      _engine.clock.start();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      final s = _engine.stats;
      final idle =
          _engine.styleLoaded &&
          s.tilesLoading == 0 &&
          s.resourcesLoading == 0 &&
          !s.busy;
      calm = idle ? calm + 1 : 0;
    }
    return true;
  }

  Future<void> _save(String name) async {
    final png = await _last!.toByteData(format: ui.ImageByteFormat.png);
    File('$out/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
  }

  /// Draws [frames] frames, the camera where [at] says, and gives what one
  /// costs.
  Future<Map<String, Object?>> _count(
    int frames,
    double Function(int) at,
  ) async {
    for (var i = 0; i < 5; i++) {
      _paint();
      await _finish();
      await _nextFrame(0);
    }
    final stats = _engine.stats..resetTimers();
    final reused = stats.gpuFramesReused;
    final paints = <int>[], whole = <int>[];
    _sent();
    for (var i = 0; i < frames; i++) {
      _at = at(i);
      final clock = Stopwatch()..start();
      _paint();
      paints.add(clock.elapsedMicroseconds);
      await _finish();
      whole.add(clock.elapsedMicroseconds);
      await _nextFrame(paints.last);
    }
    whole.sort();
    paints.sort();
    final timings = stats.timings;
    return {
      'reused': stats.gpuFramesReused - reused,
      'counts': {
        for (final MapEntry(:key, :value) in gpuCounts.entries)
          key: value / frames,
      },
      'paintMs': timings.paintMicros / 1000 / math.max(1, timings.frames),
      'wholeMedianMs': whole[frames ~/ 2] / 1000,
      'paintMedianMs': paints[frames ~/ 2] / 1000,
      'paint95Ms': paints[(frames * .95).floor()] / 1000,
      'labelMs': timings.labelMicros / 1000 / math.max(1, timings.frames),
      'placeMs': timings.placeMicros / 1000 / math.max(1, timings.frames),
    };
  }

  /// The median of what a moving frame adds to the Dart heap, less what
  /// asking for the heap adds. The heap is counted a piece at a time, so
  /// that every second frame may seem to add twice what it does: two frames
  /// are counted together.
  Future<int> _heapPerFrame() async {
    final frame = <int>[], asking = <int>[];
    for (var i = 0; i < _heapFrames; i++) {
      final a = await _heapUsed();
      final b = await _heapUsed();
      _at = (i + 1) / 40;
      _paint();
      final c = await _heapUsed();
      asking.add(b - a);
      frame.add(c - b);
      await _finish();
      await _nextFrame(0);
    }
    asking.sort();
    final pairs = [
      for (var i = 0; i + 1 < frame.length; i++) frame[i] + frame[i + 1],
    ]..sort();
    return pairs[pairs.length ~/ 2] ~/ 2 - asking[_heapFrames ~/ 2];
  }

  static final HttpClient _client = HttpClient();

  static Future<Map<String, Object?>> _ask(String method) async {
    final info = await dev.Service.getInfo();
    final id = Uri.encodeComponent(dev.Service.getIsolateId(Isolate.current)!);
    final and = method.contains('?') ? '&' : '?';
    final request = await _client.getUrl(
      info.serverUri!.resolve('$method${and}isolateId=$id'),
    );
    final response = await request.close();
    final body = jsonDecode(await response.transform(utf8.decoder).join());
    return ((body as Map)['result'] as Map).cast();
  }

  static Future<int> _heapUsed() async =>
      (await _ask('getMemoryUsage'))['heapUsage']! as int;

  /// The bytes held on the GPU by kind, after a collection.
  static Future<Map<String, int>> _held() async {
    await _ask('getAllocationProfile?gc=true');
    await Future<void>.delayed(const Duration(milliseconds: 50));
    return gpuHeld();
  }
}
