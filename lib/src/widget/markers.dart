import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../camera/mercator.dart';
import '../engine.dart';
import 'marker.dart';
import 'vmap_controller.dart';

/// The markers of a map, moved with its camera every frame without
/// building again.
class MarkerLayer extends StatelessWidget {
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
  Widget build(BuildContext context) => _Markers(
    delegate: _MarkerFlow(this),
    rests: rests,
    children: [
      for (final m in markers)
        Listener(
          key: m.key,
          behavior: HitTestBehavior.deferToChild,
          onPointerDown: (_) => onMarkerDown(),
          child: _spoken(
            m,
            m.fitted
                ? m.child
                : SizedBox(width: m.width, height: m.height, child: m.child),
          ),
        ),
    ],
  );

  /// Each marker is found by itself, by its name, and can be tapped there.
  static Widget? _spoken(VmapMarker m, Widget? child) {
    final onTap = m.onTap;
    if (onTap == null && m.name == null) return child;
    return Semantics(
      container: true,
      label: m.name,
      button: onTap == null ? null : true,
      child: onTap == null
          ? child
          : GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
              child: child,
            ),
    );
  }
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

  @override
  set delegate(FlowDelegate value) {
    (value as _MarkerFlow).shown = (delegate as _MarkerFlow).shown;
    super.delegate = value;
  }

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
  _MarkerFlow(this.layer)
    : markers = List.of(layer.markers),
      super(repaint: Listenable.merge([layer.controller, layer.engine]));

  final MarkerLayer layer;

  /// A copy: a list edited in place and given again is told from the one
  /// it was.
  final List<VmapMarker> markers;

  /// The markers last painted, handed on to the delegate after this one, as
  /// not every one paints.
  Set<int> shown = {};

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
