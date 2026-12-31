import 'package:flutter/widgets.dart';

import '../access/focus_ring.dart';
import '../access/words.dart';
import '../widget/vmap_controller.dart';
import '../widget/when_built.dart';
import 'control_look.dart';

/// Two buttons that zoom the map in and out: for whoever cannot pinch, with
/// one finger, a mouse without a wheel, a switch or their voice.
///
/// Put it over the map in a [Stack], given the map's controller.
class VmapZoomButtons extends StatefulWidget {
  /// Buttons that zoom the map [controller] moves.
  const VmapZoomButtons(this.controller, {this.size = 48, this.look, super.key})
    : assert(size > 0);

  final VmapController controller;

  /// How wide each is, in logical pixels.
  final double size;

  /// Their colours, which follow the map's background when null.
  final VmapControlLook? look;

  @override
  State<VmapZoomButtons> createState() => _VmapZoomButtonsState();
}

class _VmapZoomButtonsState extends State<VmapZoomButtons> {
  late (bool, bool) _can = _now;

  /// Whether the map can go closer, and whether further away.
  (bool, bool) get _now {
    final target = widget.controller.gestureTarget;
    final zoom =
        (widget.controller.destination ?? widget.controller.camera).zoom;
    return (zoom < target.maxZoom - 0.01, zoom > target.minZoom + 0.01);
  }

  void _moved() => whenBuilt(this, () {
    if (_now != _can) setState(() => _can = _now);
  });

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_moved);
  }

  @override
  void didUpdateWidget(VmapZoomButtons old) {
    super.didUpdateWidget(old);
    if (!identical(old.controller, widget.controller)) {
      old.controller.removeListener(_moved);
      widget.controller.addListener(_moved);
    }
    _can = _now;
  }

  @override
  void dispose() {
    widget.controller.removeListener(_moved);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ControlLookBuilder(
    controller: widget.controller,
    look: widget.look,
    builder: (context, look, _) {
      final words = VmapWords.of(context);
      final (closer, further) = _can;
      final corner = Radius.circular(widget.size / 5);
      return DecoratedBox(
        decoration: BoxDecoration(
          color: look.surface,
          borderRadius: BorderRadius.all(corner),
          boxShadow: [
            BoxShadow(
              color: look.shadow,
              blurRadius: 4,
              offset: const Offset(0, 1),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (label, by, can) in [
              (words.zoomIn, 1, closer),
              (words.zoomOut, -1, further),
            ])
              MapButton(
                label: label,
                enabled: can,
                onTap: () => widget.controller.zoomLevels(by),
                child: CustomPaint(
                  size: Size.square(widget.size),
                  painter: _Sign(
                    look.ink.withValues(alpha: can ? 1 : 0.35),
                    plus: by > 0,
                  ),
                ),
              ),
          ],
        ),
      );
    },
  );
}

class _Sign extends CustomPainter {
  const _Sign(this.color, {required this.plus});

  final Color color;
  final bool plus;

  @override
  void paint(Canvas canvas, Size size) {
    final at = size.center(Offset.zero), r = size.width * 0.16;
    final pen = Paint()
      ..color = color
      ..strokeWidth = size.width * 0.045
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(at - Offset(r, 0), at + Offset(r, 0), pen);
    if (plus) canvas.drawLine(at - Offset(0, r), at + Offset(0, r), pen);
  }

  @override
  bool shouldRepaint(_Sign old) => old.color != color || old.plus != plus;
}
