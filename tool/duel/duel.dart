import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_displaymode/flutter_displaymode.dart';
import 'package:maplibre/maplibre.dart' as ml;
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:vmap/vmap.dart';

import 'main.dart' show Pace;

const _rival = bool.fromEnvironment('RIVAL');
const _style = 'https://tiles.openfreemap.org/styles/liberty';
const _wait = 10.0, _run = 10.0, _rest = 5.0;

typedef Leg = (String, double, double, double, double, double);
const _legs = <Leg>[
  ('erbil60', 36.1912, 44.0092, 16.2, 16.2, 60),
  ('newyork60', 40.7075, -74.0095, 15.7, 15.7, 60),
  ('flatzoom', 36.1912, 44.0092, 14, 16.5, 0),
];

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (Platform.isAndroid) await FlutterDisplayMode.setHighRefreshRate();
  runApp(const MaterialApp(debugShowCheckedModeBanner: false, home: Duel()));
}

/// Processor time this app has used, in ms.
double _cpu() {
  if (Platform.isAndroid || Platform.isLinux) {
    final s = File('/proc/self/stat').readAsStringSync();
    final f = s.substring(s.lastIndexOf(')') + 2).split(' ');
    return (int.parse(f[11]) + int.parse(f[12])) * 10.0;
  }
  final t =
      Process.runSync('ps', ['-o', 'time=', '-p', '$pid']).stdout as String;
  return t.trim().split(':').fold(0.0, (a, b) => a * 60 + double.parse(b)) *
      1000;
}

class Duel extends StatefulWidget {
  const Duel({super.key});
  @override
  State<Duel> createState() => _DuelState();
}

class _DuelState extends State<Duel> with SingleTickerProviderStateMixin {
  final _ours = VmapController(_at(_legs[0], 0));
  ml.MapController? _theirs;
  late final Ticker _ticker = createTicker(_tick);
  final _clock = Stopwatch()..start();
  final _frames = <ui.FrameTiming>[];
  final _out = <String, Object?>{};
  int _phase = -1;
  double _cpu0 = 0, _t0 = 0;
  int? _full;

  static VmapCamera _at(Leg l, double u) => VmapCamera(
    center: LatLng(l.$2, l.$3),
    zoom: l.$4 + (l.$5 - l.$4) * u,
    pitch: l.$6,
    bearing: l.$6 == 0 ? 0 : 20 + 60 * u,
  );

  static ml.CameraUpdate _to(VmapCamera c) => ml.CameraUpdate.position(
    center: ml.Geographic(lon: c.center.longitude, lat: c.center.latitude),
    zoom: c.zoom - 0,
    pitch: c.pitch,
    bearing: c.bearing,
  );

  void _set(VmapCamera c) {
    if (_rival) {
      _theirs?.moveCamera(_to(c));
    } else {
      _ours.camera = c;
    }
  }

  @override
  void initState() {
    super.initState();
    SchedulerBinding.instance.addTimingsCallback(_frames.addAll);
    _loop();
  }

  double _u = 0;
  Leg _leg = _legs[0];
  void _tick(Duration e) {
    _u = (e.inMicroseconds / 1e6 / _run).clamp(0, 1);
    _set(_at(_leg, _u));
  }

  Future<void> _sleep(double s) =>
      Future.delayed(Duration(milliseconds: (s * 1000).round()));

  void _begin() {
    _frames.clear();
    _cpu0 = _cpu();
    _t0 = _clock.elapsedMicroseconds / 1e6;
  }

  Map<String, Object?> _end() {
    final s = _clock.elapsedMicroseconds / 1e6 - _t0;
    final cpu = _cpu() - _cpu0;
    final p = Pace.of(_frames);
    double pct(double q) {
      final v = [for (final f in _frames) f.buildDuration.inMicroseconds / 1000]
        ..sort();
      return v.isEmpty ? 0 : v[((v.length - 1) * q).round()];
    }

    return {
      'cpu_ms_per_s': (cpu / s).round(),
      'flutter_frames': _frames.length,
      'skipped': p.skipped,
      'worst': p.worstGap.round(),
      'b50': pct(.5),
      'b99': pct(.99),
      'rss_mb': ProcessInfo.currentRss >> 20,
      'max_rss_mb': ProcessInfo.maxRss >> 20,
    };
  }

  final _key = GlobalKey();
  Future<void> _shot(String name) async {
    final dir = Platform.isAndroid ? null : Platform.environment['OUT'];
    if (dir == null) return;
    final b = _key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final i = await b.toImage(pixelRatio: 2);
    final d = await i.toByteData(format: ui.ImageByteFormat.png);
    File('$dir-$name.png').writeAsBytesSync(d!.buffer.asUint8List());
  }

  Future<void> _loop() async {
    for (_phase = 0; _phase < _legs.length; _phase++) {
      _leg = _legs[_phase];
      if (_phase > 0) _set(_at(_leg, 0));
      await _sleep(_wait);
      await _shot(_leg.$1);
      await _sleep(1);
      _begin();
      _ticker.start();
      await _sleep(_run);
      _ticker.stop();
      _out[_leg.$1] = _end();
      await _sleep(4);
      _begin();
      await _sleep(_rest);
      _out['${_leg.$1}-still'] = _end();
    }
    if (!Platform.isAndroid) {
      stdout.writeln('DUEL ${jsonEncode(_out)}');
      await stdout.flush();
      exit(0);
    }
    final dir = await getExternalStorageDirectory();
    File('${dir!.path}/bench.json').writeAsStringSync(jsonEncode(_out));
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    key: _key,
    child: _rival
        ? ml.MapLibreMap(
            options: ml.MapOptions(
              style: const ml.MapStyle.url(_style),
              initCamera: _to(_at(_legs[0], 0)),
              maxPitch: const ml.PitchLimit.fixed(85),
              bearingLimit: ml.BearingLimit.free(),
            ),
            onMapCreated: (c) => _theirs = c,
          )
        : Vmap(controller: _ours, style: const VmapStyle.url(_style)),
  );
}
