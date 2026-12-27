import 'package:flutter/widgets.dart';

/// The outline of what has the keyboard's focus: blue within white, to be
/// seen on any map.
class FocusRing extends StatelessWidget {
  const FocusRing({
    required this.shown,
    required this.child,
    this.round = false,
    this.inside = false,
    super.key,
  });

  final bool shown;
  final bool round;

  /// Drawn within the edge of [child] rather than around it.
  final bool inside;
  final Widget child;

  @override
  Widget build(BuildContext context) => CustomPaint(
    foregroundPainter: shown ? _Ring(round, inside) : null,
    child: child,
  );
}

class _Ring extends CustomPainter {
  const _Ring(this.round, this.inside);

  final bool round, inside;

  @override
  void paint(Canvas canvas, Size size) {
    final edge = (Offset.zero & size).inflate(inside ? -2.5 : 2.5);
    final pen = Paint()..style = PaintingStyle.stroke;
    void ring() => round
        ? canvas.drawOval(edge, pen)
        : canvas.drawRRect(
            RRect.fromRectAndRadius(edge, Radius.circular(inside ? 0 : 5)),
            pen,
          );
    pen
      ..strokeWidth = 5
      ..color = const Color(0xFFFFFFFF);
    ring();
    pen
      ..strokeWidth = 2.5
      ..color = const Color(0xFF0B57D0);
    ring();
  }

  @override
  bool hitTest(Offset position) => false;

  @override
  bool shouldRepaint(_Ring old) => old.round != round || old.inside != inside;
}

/// A button of the map: reached by the keyboard, with a ring while it is
/// there, and by a screen reader, by its [label].
class MapButton extends StatefulWidget {
  const MapButton({
    required this.onTap,
    required this.child,
    this.label,
    this.enabled = true,
    this.round = false,
    this.focusNode,
    super.key,
  });

  final VoidCallback onTap;
  final String? label;
  final bool enabled;
  final bool round;
  final FocusNode? focusNode;
  final Widget? child;

  @override
  State<MapButton> createState() => _MapButtonState();
}

class _MapButtonState extends State<MapButton> {
  bool _ringed = false;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    enabled: widget.enabled ? null : false,
    label: widget.label,
    onTap: widget.enabled ? widget.onTap : null,
    child: FocusableActionDetector(
      enabled: widget.enabled,
      focusNode: widget.focusNode,
      mouseCursor: widget.enabled
          ? SystemMouseCursors.click
          : MouseCursor.defer,
      onShowFocusHighlight: (shown) => setState(() => _ringed = shown),
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) => widget.onTap(),
        ),
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: widget.enabled ? widget.onTap : null,
        child: FocusRing(
          shown: _ringed,
          round: widget.round,
          child: widget.child ?? const SizedBox.expand(),
        ),
      ),
    ),
  );
}
