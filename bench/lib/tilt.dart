import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:flutter_displaymode/flutter_displaymode.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:vmap/vmap.dart';

import 'main.dart' show Pace;

const _dark = bool.fromEnvironment('DARK');
const _wait = 9.0, _run = 12.0;

typedef Leg = (String, double, double, double, double, double);
const _legs = <Leg>[
  ('erbil', 36.1912, 44.0092, 16.2, 16.2, 60),
  ('newyork', 40.7075, -74.0095, 15.7, 15.7, 68),
  ('flatzoom', 36.1912, 44.0092, 14, 16.5, 0),
];

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (Platform.isAndroid) await FlutterDisplayMode.setHighRefreshRate();
  runApp(const Tilt());
}

class Tilt extends StatefulWidget {
  const Tilt({super.key});
  @override
  State<Tilt> createState() => _TiltState();
}

class _TiltState extends State<Tilt> with SingleTickerProviderStateMixin {
  final _map = VmapController(_at(_legs[0], 0));
  late final Ticker _ticker = createTicker(_tick)..start();
  final _frames = [for (final _ in _legs) <ui.FrameTiming>[]];
  int _leg = 0;
  bool _moving = false, _done = false;

  static VmapCamera _at(Leg l, double u) => VmapCamera(
    center: LatLng(l.$2, l.$3),
    zoom: l.$4 + (l.$5 - l.$4) * u,
    pitch: l.$6,
    bearing: l.$6 == 0 ? 0 : 20 + 60 * u,
  );

  @override
  void initState() {
    super.initState();
    _ticker;
    SchedulerBinding.instance.addTimingsCallback((t) {
      if (_moving) _frames[_leg].addAll(t);
    });
  }

  void _tick(Duration e) {
    if (_done) return;
    final t = e.inMicroseconds / 1e6;
    final leg = t ~/ (_wait + _run);
    if (leg >= _legs.length) {
      _done = true;
      _moving = false;
      Future<void>.delayed(const Duration(seconds: 1), _report);
      return;
    }
    final at = t - leg * (_wait + _run);
    if (leg != _leg) {
      _leg = leg;
      _map.camera = _at(_legs[leg], 0);
    }
    _moving = at > _wait + 0.3;
    if (at > _wait) _map.camera = _at(_legs[leg], (at - _wait) / _run);
  }

  Future<void> _report() async {
    double pct(Iterable<Duration> d, double p) {
      final v = [for (final x in d) x.inMicroseconds / 1000]..sort();
      return v.isEmpty ? 0 : v[((v.length - 1) * p).round()];
    }

    final out = {
      for (final (i, l) in _legs.indexed)
        l.$1: () {
          final f = _frames[i], p = Pace.of(f);
          return {
            'frames': f.length,
            'interval': p.interval,
            'skipped': p.skipped,
            'worst': p.worstGap,
            'b50': pct(f.map((x) => x.buildDuration), .5),
            'b99': pct(f.map((x) => x.buildDuration), .99),
            'r50': pct(f.map((x) => x.rasterDuration), .5),
            'r99': pct(f.map((x) => x.rasterDuration), .99),
          };
        }(),
    };
    if (!Platform.isAndroid) {
      stdout.writeln('TILT ${jsonEncode(out)}');
      exit(0);
    }
    final dir = await getExternalStorageDirectory();
    File('${dir!.path}/bench.json').writeAsStringSync(jsonEncode(out));
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    home: Vmap(
      controller: _map,
      style: VmapStyle.builtIn(
        palette: _dark ? VmapPalette.dark : VmapPalette.light,
      ),
    ),
  );
}
