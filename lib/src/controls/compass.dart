import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../widget/vmap_controller.dart';
import 'control_look.dart';

/// A compass that turns and tilts with the map, and on a tap turns the map
/// north and lays it flat. It is away while the map is so already.
///
/// Put it over the map in a [Stack], given the map's controller:
///
/// ```dart
/// Stack(children: [
///   Vmap(controller: controller),
///   Positioned(top: 12, right: 12, child: VmapCompass(controller)),
/// ])
/// ```
class VmapCompass extends StatefulWidget {
  /// A compass of the map [controller] moves.
  const VmapCompass(
    this.controller, {
    this.size = 44,
    this.look,
    this.alwaysShown = false,
    this.onTap,
    this.semanticLabel = 'Turn the map north',
    super.key,
  });

  final VmapController controller;

  /// How wide it is, in logical pixels.
  final double size;

  /// Its colours, which follow the map's background when null.
  final VmapControlLook? look;

  /// Shows it also while the map faces north and lies flat.
  final bool alwaysShown;

  /// What a tap does in place of turning the map north.
  final VoidCallback? onTap;

  /// What screen readers call it.
  final String semanticLabel;

  @override
  State<VmapCompass> createState() => _VmapCompassState();
}

class _VmapCompassState extends State<VmapCompass> {
  late bool _shown = _turned;

  bool get _turned {
    final camera = widget.controller.camera;
    final off = (camera.bearing + 180) % 360 - 180;
    return widget.alwaysShown ||
        off.abs() > 0.1 ||
        camera.pitch > 0.1 ||
        camera.roll.abs() > 0.1;
  }

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_moved);
  }

  @override
  void didUpdateWidget(VmapCompass old) {
    super.didUpdateWidget(old);
    if (!identical(old.controller, widget.controller)) {
      old.controller.removeListener(_moved);
      widget.controller.addListener(_moved);
    }
    _shown = _turned;
  }

  @override
  void dispose() {
    widget.controller.removeListener(_moved);
    super.dispose();
  }

  void _moved() {
    if (_turned != _shown) setState(() => _shown = _turned);
  }

  void _tap() {
    if (widget.onTap case final onTap?) return onTap();
    final controller = widget.controller;
    unawaited(
      controller.easeTo(
        controller.camera.copyWith(bearing: 0, pitch: 0, roll: 0),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    ignoring: !_shown,
    child: ExcludeSemantics(
      excluding: !_shown,
      child: AnimatedOpacity(
        opacity: _shown ? 1 : 0,
        duration: const Duration(milliseconds: 200),
        child: Semantics(
          button: true,
          label: widget.semanticLabel,
          onTap: _tap,
          child: FocusableActionDetector(
            enabled: _shown,
            mouseCursor: SystemMouseCursors.click,
            actions: {
              ActivateIntent: CallbackAction<ActivateIntent>(
                onInvoke: (_) => _tap(),
              ),
            },
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTap: _tap,
              child: ControlLookBuilder(
                controller: widget.controller,
                look: widget.look,
                builder: (context, look, _) => RepaintBoundary(
                  child: CustomPaint(
                    size: Size.square(widget.size),
                    painter: _CompassPainter(widget.controller, look),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _CompassPainter extends CustomPainter {
  _CompassPainter(this.controller, this.look) : super(repaint: controller);

  final VmapController controller;
  final VmapControlLook look;

  @override
  void paint(Canvas canvas, Size size) {
    final camera = controller.camera;
    final r = size.shortestSide / 2;
    canvas.translate(size.width / 2, size.height / 2);
    final paint = Paint()..color = look.shadow;
    canvas
      ..drawCircle(
        Offset(0, r * 0.05),
        r * 0.94,
        paint..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.08),
      )
      ..drawCircle(
        Offset.zero,
        r * 0.92,
        paint
          ..maskFilter = null
          ..color = look.surface,
      )
      ..rotate(-camera.roll * math.pi / 180)
      ..scale(1, math.cos(math.min(camera.pitch, 75) * math.pi / 180))
      ..rotate(-camera.bearing * math.pi / 180);
    final ticks = Paint()
      ..color = look.ink.withValues(alpha: 0.35)
      ..strokeWidth = r * 0.06
      ..strokeCap = StrokeCap.round;
    for (var i = 1; i < 4; i++) {
      final a = i * math.pi / 2;
      final out = Offset(math.sin(a), -math.cos(a));
      canvas.drawLine(out * r * 0.68, out * r * 0.76, ticks);
    }
    final long = r * 0.7, wide = r * 0.23;
    Path half(double way) => Path()
      ..moveTo(0, -long * way)
      ..lineTo(wide, 0)
      ..lineTo(-wide, 0)
      ..close();
    canvas
      ..drawPath(half(1), paint..color = look.north)
      ..drawPath(half(-0.86), paint..color = look.ink.withValues(alpha: 0.45))
      ..drawCircle(Offset.zero, r * 0.08, paint..color = look.surface);
  }

  @override
  bool shouldRepaint(_CompassPainter old) =>
      old.controller != controller || old.look != look;
}
