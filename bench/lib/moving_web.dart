import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vmap/vmap.dart';

import 'traffic.dart';

/// A route and `?things=1000` moving things over a map in a browser, at
/// `?lat=..&lon=..&zoom=..&pitch=..&bearing=..` in the style at `?style=..`.
/// With `?still` nothing is told to move after the start.
void main() {
  final query = Uri.base.queryParameters;
  double number(String name, double other) =>
      double.tryParse(query[name] ?? '') ?? other;
  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      home: _Moving(
        camera: VmapCamera(
          center: LatLng(number('lat', 48.8606), number('lon', 2.3376)),
          zoom: number('zoom', 16.5),
          pitch: number('pitch', 60),
          bearing: number('bearing', 20),
        ),
        style: switch (query['style']) {
          final address? => VmapStyle.url(address),
          null => VmapStyle.builtIn(),
        },
        count: number('things', 1000).round(),
        still: query.containsKey('still'),
      ),
    ),
  );
}

class _Moving extends StatefulWidget {
  const _Moving({
    required this.camera,
    required this.style,
    required this.count,
    required this.still,
  });

  final VmapCamera camera;
  final VmapStyle style;
  final int count;
  final bool still;

  @override
  State<_Moving> createState() => _MovingState();
}

class _MovingState extends State<_Moving> with SingleTickerProviderStateMixin {
  late final Traffic _traffic = Traffic(widget.camera, widget.count);
  late final Ticker _ticker = createTicker(_tick);

  @override
  void initState() {
    super.initState();
    _traffic.drive(0);
    if (!widget.still) _ticker.start();
  }

  void _tick(Duration since) {
    _traffic
      ..drive(since.inMilliseconds / 60000 % 1)
      ..tell(widget.count ~/ 60);
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Vmap(
    initialCamera: widget.camera,
    style: widget.style,
    customLayers: _traffic.layers,
  );
}
