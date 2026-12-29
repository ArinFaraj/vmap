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
    this.shown,
    super.key,
  });

  final VoidCallback onTap;
  final String? label;
  final bool enabled;
  final bool round;

  /// Whether it is in view, asked when the Tab key looks for its next stop.
  final bool Function()? shown;
  final Widget? child;

  @override
  State<MapButton> createState() => _MapButtonState();
}

class _MapButtonState extends State<MapButton> {
  late final FocusNode _node = InViewNode(
    () => widget.shown?.call() ?? true,
    canRequestFocus: widget.enabled,
  );
  bool _ringed = false;

  @override
  void dispose() {
    _node.dispose();
    super.dispose();
  }

  void _focused(bool focused) {
    final ringed =
        focused &&
        FocusManager.instance.highlightMode == FocusHighlightMode.traditional;
    if (ringed != _ringed) setState(() => _ringed = ringed);
  }

  @override
  void didUpdateWidget(MapButton old) {
    super.didUpdateWidget(old);
    if (old.enabled == widget.enabled) return;
    _heard = null;
    _node.canRequestFocus = widget.enabled;
  }

  /// All between the button and its face, built once: markers are given again
  /// each time their page builds, by the hundred.
  Widget? _heard;

  Widget _hears() => Actions(
    actions: {
      ActivateIntent: CallbackAction<ActivateIntent>(
        onInvoke: (_) => widget.onTap(),
      ),
    },
    child: Focus.withExternalFocusNode(
      focusNode: _node,
      onFocusChange: _focused,
      child: MouseRegion(
        cursor: widget.enabled ? SystemMouseCursors.click : MouseCursor.defer,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTap: widget.enabled ? () => widget.onTap() : null,
          child: const _ButtonFace(),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    enabled: widget.enabled ? null : false,
    label: widget.label,
    onTap: widget.enabled ? widget.onTap : null,
    child: _ButtonLook(
      ringed: _ringed,
      round: widget.round,
      face: widget.child,
      child: _heard ??= _hears(),
    ),
  );
}

class _ButtonLook extends InheritedWidget {
  const _ButtonLook({
    required this.ringed,
    required this.round,
    required this.face,
    required super.child,
  });

  final bool ringed, round;
  final Widget? face;

  @override
  bool updateShouldNotify(_ButtonLook old) =>
      old.ringed != ringed || old.round != round || old.face != face;
}

class _ButtonFace extends StatelessWidget {
  const _ButtonFace();

  @override
  Widget build(BuildContext context) {
    final look = context.dependOnInheritedWidgetOfExactType<_ButtonLook>()!;
    return FocusRing(
      shown: look.ringed,
      round: look.round,
      child: look.face ?? const SizedBox.expand(),
    );
  }
}

/// Keeps the Tab key from what it holds while that is out of view.
class InViewNode extends FocusNode {
  InViewNode(this._shown, {super.canRequestFocus});

  final bool Function() _shown;

  @override
  bool get skipTraversal => super.skipTraversal || !_shown();

  @override
  bool get descendantsAreTraversable =>
      super.descendantsAreTraversable && _shown();
}
