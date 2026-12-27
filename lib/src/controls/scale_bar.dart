import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../camera/map_camera.dart';
import '../terrain/terrain.dart' show earthCircumference;
import '../widget/vmap_controller.dart';
import 'control_look.dart';

/// What a [VmapScaleBar] measures in.
enum VmapUnits {
  /// Metres and kilometres.
  metric,

  /// Feet and miles.
  imperial,

  /// Nautical miles.
  nautical,
}

/// A bar as long as a round distance at the middle of the map.
///
/// Put it over the map in a [Stack], given the map's controller.
class VmapScaleBar extends StatelessWidget {
  /// A scale bar of the map [controller] moves.
  const VmapScaleBar(
    this.controller, {
    this.units = VmapUnits.metric,
    this.maxWidth = 100,
    this.look,
    this.format,
    super.key,
  }) : assert(maxWidth > 0);

  final VmapController controller;
  final VmapUnits units;

  /// How long the bar may be, in logical pixels.
  final double maxWidth;

  /// Its colours, which follow the map's background when null.
  final VmapControlLook? look;

  /// Writes the distance, for an app in another language: [value] is round,
  /// and [unit] one of `m`, `km`, `ft`, `mi` and `nm`.
  final String Function(double value, String unit)? format;

  /// The longest round distance at most [maxWidth] logical pixels long at
  /// the middle of [camera], and how long it is.
  static ({double value, String unit, double width}) measure(
    VmapCamera camera,
    double maxWidth, [
    VmapUnits units = VmapUnits.metric,
  ]) {
    final across =
        earthCircumference *
        math.cos(camera.center.latitude * math.pi / 180).abs() /
        (512 * math.pow(2, camera.zoom)) *
        maxWidth;
    final (unit, metres) = switch (units) {
      VmapUnits.metric => across >= 1000 ? ('km', 1000.0) : ('m', 1.0),
      VmapUnits.imperial =>
        across >= 1609.344 ? ('mi', 1609.344) : ('ft', 0.3048),
      VmapUnits.nautical => ('nm', 1852.0),
    };
    final most = across / metres;
    final value = _round(most);
    return (value: value, unit: unit, width: maxWidth * value / most);
  }

  /// The largest of 1, 2, 3 and 5 times a power of ten that is no more than
  /// [most].
  static double _round(double most) {
    if (!(most > 0) || !most.isFinite) return 0;
    var power = math.pow(10, (math.log(most) / math.ln10).floor()).toDouble();
    if (power * 10 <= most) power *= 10;
    if (power > most) power /= 10;
    final d = most / power;
    return power *
        (d >= 5
            ? 5
            : d >= 3
            ? 3
            : d >= 2
            ? 2
            : 1);
  }

  static String _write(double value, String unit) {
    if (value >= 1) return '${value.round()} $unit';
    final digits = (-math.log(value) / math.ln10 - 1e-9).ceil();
    return '${value.toStringAsFixed(math.max(digits, 1))} $unit';
  }

  @override
  Widget build(BuildContext context) => ControlLookBuilder(
    controller: controller,
    look: look,
    builder: (context, look, _) => _Bar(this, look),
  );
}

class _Bar extends StatefulWidget {
  const _Bar(this.bar, this.look);

  final VmapScaleBar bar;
  final VmapControlLook look;

  @override
  State<_Bar> createState() => _BarState();
}

class _BarState extends State<_Bar> {
  /// What is drawn, to half a pixel, so a map moved sideways or turned does
  /// not draw its bar again.
  late final ValueNotifier<(double, String, double)> _shown = ValueNotifier(
    _measure(),
  );

  (double, String, double) _measure() {
    final bar = widget.bar;
    final (:value, :unit, :width) = VmapScaleBar.measure(
      bar.controller.camera,
      bar.maxWidth,
      bar.units,
    );
    return (value, unit, (width * 2).round() / 2);
  }

  void _moved() => _shown.value = _measure();

  @override
  void initState() {
    super.initState();
    widget.bar.controller.addListener(_moved);
  }

  @override
  void didUpdateWidget(_Bar old) {
    super.didUpdateWidget(old);
    if (!identical(old.bar.controller, widget.bar.controller)) {
      old.bar.controller.removeListener(_moved);
      widget.bar.controller.addListener(_moved);
    }
    _moved();
  }

  @override
  void dispose() {
    widget.bar.controller.removeListener(_moved);
    _shown.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.maybeOf(context) ?? TextDirection.ltr;
    return IgnorePointer(
      child: ValueListenableBuilder(
        valueListenable: _shown,
        builder: (context, shown, _) {
          final (value, unit, width) = shown;
          final text = (widget.bar.format ?? VmapScaleBar._write)(value, unit);
          return Semantics(
            label: text,
            child: RepaintBoundary(
              child: CustomPaint(
                size: Size(
                  widget.bar.maxWidth + 4,
                  scaler.scale(_BarPainter.fontSize) * 1.25 + 10,
                ),
                painter: _BarPainter(
                  text,
                  width,
                  widget.look,
                  scaler,
                  direction,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _BarPainter extends CustomPainter {
  _BarPainter(this.text, this.width, this.look, this.scaler, this.direction);

  static const fontSize = 11.0;

  final String text;
  final double width;
  final VmapControlLook look;
  final TextScaler scaler;
  final TextDirection direction;

  @override
  void paint(Canvas canvas, Size size) {
    final left = direction == TextDirection.ltr ? 2.0 : size.width - width - 2;
    final bottom = size.height - 2.5;
    final line = Path()
      ..moveTo(left, bottom - 5)
      ..lineTo(left, bottom)
      ..lineTo(left + width, bottom)
      ..lineTo(left + width, bottom - 5);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas
      ..drawPath(
        line,
        pen
          ..strokeWidth = 4.5
          ..color = look.surface.withValues(alpha: 0.85),
      )
      ..drawPath(
        line,
        pen
          ..strokeWidth = 1.75
          ..color = look.ink,
      );
    void write(Paint ink) {
      final laid = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            inherit: false,
            fontSize: fontSize,
            height: 1.25,
            fontWeight: FontWeight.w600,
            foreground: ink,
          ),
        ),
        textDirection: direction,
        textScaler: scaler,
      )..layout();
      final x = math.max(
        2.0,
        math.min(left + (width - laid.width) / 2, size.width - laid.width - 2),
      );
      laid
        ..paint(canvas, Offset(x, bottom - 4 - laid.height))
        ..dispose();
    }

    write(
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeJoin = StrokeJoin.round
        ..color = look.surface.withValues(alpha: 0.85),
    );
    write(Paint()..color = look.ink);
  }

  @override
  bool shouldRepaint(_BarPainter old) =>
      old.text != text ||
      old.width != width ||
      old.look != look ||
      old.scaler != scaler ||
      old.direction != direction;
}
