import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../access/focus_ring.dart';
import '../camera/mercator.dart';
import '../engine.dart';
import 'marker.dart';
import 'vmap_controller.dart';

/// The markers of a map, moved with its camera every frame without
/// building again.
class MarkerLayer extends StatefulWidget {
  const MarkerLayer({
    required this.controller,
    required this.engine,
    required this.markers,
    required this.onMarkerDown,
    required this.onSizes,
    required this.rests,
    super.key,
  });

  final VmapController controller;

  /// Draws the ground the markers stand on, which can rise while the camera
  /// rests.
  final VmapEngine engine;
  final List<VmapMarker> markers;

  /// Told when a pointer goes down on a marker, before the map hears it.
  final VoidCallback onMarkerDown;

  /// Told while painting of the size of each marker, when there are
  /// [VmapMarker.fitted] ones.
  final void Function(List<Size> sizes) onSizes;

  /// Tells each time the camera comes to rest. Screen readers are told only
  /// then where the markers are, not on every frame of a moving map.
  final Listenable rests;

  @override
  State<MarkerLayer> createState() => _MarkerLayerState();
}

class _MarkerLayerState extends State<MarkerLayer> {
  /// The markers last painted.
  final Set<int> _shown = {};

  @override
  Widget build(BuildContext context) => _Markers(
    delegate: _MarkerFlow(widget, _shown),
    rests: widget.rests,
    children: [
      for (final (i, m) in widget.markers.indexed)
        Listener(
          key: m.key,
          behavior: HitTestBehavior.deferToChild,
          onPointerDown: (_) => widget.onMarkerDown(),
          child: _reached(
            i,
            m,
            m.fitted
                ? m.child
                : SizedBox(width: m.width, height: m.height, child: m.child),
          ),
        ),
    ],
  );

  /// Each marker is found by itself, by its name, and can be tapped there.
  Widget _reached(int i, VmapMarker m, Widget? child) {
    final onTap = m.onTap;
    if (onTap == null && m.name == null && m.child == null) return child!;
    final reached = onTap == null
        ? Semantics(container: true, label: m.name, child: child)
        : MapButton(label: m.name, onTap: onTap, child: child);
    return _InView(shown: () => _shown.contains(i), child: reached);
  }
}

/// Keeps the keyboard from a marker that is out of view.
class _InView extends StatefulWidget {
  const _InView({required this.shown, required this.child});

  final bool Function() shown;
  final Widget child;

  @override
  State<_InView> createState() => _InViewState();
}

class _InViewState extends State<_InView> {
  late final FocusNode _node = _InViewNode(() => widget.shown());

  @override
  void dispose() {
    _node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Focus.withExternalFocusNode(
    focusNode: _node,
    includeSemantics: false,
    child: widget.child,
  );
}

class _InViewNode extends FocusNode {
  _InViewNode(this._shown) : super(skipTraversal: true, canRequestFocus: false);

  final bool Function() _shown;

  @override
  bool get descendantsAreTraversable =>
      super.descendantsAreTraversable && _shown();
}

class _Markers extends Flow {
  _Markers({required super.delegate, required this.rests, super.children})
    : super(clipBehavior: Clip.hardEdge);

  final Listenable rests;

  @override
  RenderFlow createRenderObject(BuildContext context) =>
      _RenderMarkers(delegate as _MarkerFlow, rests);

  @override
  void updateRenderObject(BuildContext context, _RenderMarkers renderObject) {
    super.updateRenderObject(context, renderObject);
    renderObject.rests = rests;
  }
}

/// Leaves markers out of view out of the semantics tree, where [RenderFlow]
/// would have them in the map's corner.
class _RenderMarkers extends RenderFlow {
  _RenderMarkers(_MarkerFlow delegate, this._rests)
    : super(delegate: delegate, clipBehavior: Clip.hardEdge);

  Listenable _rests;
  set rests(Listenable value) {
    if (value == _rests) return;
    if (attached) {
      _rests.removeListener(markNeedsSemanticsUpdate);
      value.addListener(markNeedsSemanticsUpdate);
    }
    _rests = value;
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _rests.addListener(markNeedsSemanticsUpdate);
  }

  @override
  void detach() {
    _rests.removeListener(markNeedsSemanticsUpdate);
    super.detach();
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    final shown = (delegate as _MarkerFlow).shown;
    var i = 0;
    visitChildren((child) {
      if (shown.contains(i++)) visitor(child);
    });
  }
}

class _MarkerFlow extends FlowDelegate {
  _MarkerFlow(this.layer, this.shown)
    : markers = List.of(layer.markers),
      super(repaint: Listenable.merge([layer.controller, layer.engine]));

  final MarkerLayer layer;

  /// A copy: a list edited in place and given again is told from the one
  /// it was.
  final List<VmapMarker> markers;

  /// The markers last painted, by this delegate or one before it, as not
  /// every one paints.
  final Set<int> shown;

  @override
  BoxConstraints getConstraintsForChild(int i, BoxConstraints constraints) =>
      markers[i].fitted
      ? BoxConstraints.loose(constraints.biggest)
      : BoxConstraints.tight(Size(markers[i].width, markers[i].height));

  @override
  void paintChildren(FlowPaintingContext context) {
    shown.clear();
    final size = context.size;
    if (size.isEmpty) return;
    final ground = layer.controller.ground;
    if (markers.any((m) => m.fitted)) {
      layer.onSizes([
        for (var i = 0; i < context.childCount; i++) context.getChildSize(i)!,
      ]);
    }
    for (var i = 0; i < context.childCount; i++) {
      final m = markers[i];
      final wx = worldX(m.point.longitude), wy = worldY(m.point.latitude);
      final at = ground.toScreen(wx, wy);
      if (at == null) continue;
      final box = context.getChildSize(i)!;
      final a = m.alignment ?? Alignment.center;
      final left = at.dx + (a.x - 1) * box.width / 2;
      final top = at.dy + (a.y - 1) * box.height / 2;
      if (left > size.width ||
          top > size.height ||
          left + box.width < 0 ||
          top + box.height < 0) {
        continue;
      }
      shown.add(i);
      context.paintChild(
        i,
        transform: Matrix4.translationValues(left, top, 0),
        opacity: ground.showing(wx, wy),
      );
    }
  }

  @override
  bool shouldRepaint(_MarkerFlow old) =>
      old.layer.controller != layer.controller ||
      old.layer.engine != layer.engine ||
      !listEquals(old.markers, markers);

  @override
  bool shouldRelayout(_MarkerFlow old) =>
      !sameMarkerRooms(old.markers, markers);
}
