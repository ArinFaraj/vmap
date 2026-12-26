import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../engine.dart';
import '../widget/vmap_controller.dart';

/// The colours of the map's controls: the compass, the scale bar and the
/// user's location.
@immutable
class VmapControlLook {
  /// Controls of the given colours.
  const VmapControlLook({
    required this.surface,
    required this.ink,
    required this.north,
    required this.location,
    required this.stale,
    required this.shadow,
  });

  /// On the built in style by day, and on any light map.
  static const light = VmapControlLook(
    surface: Color(0xFFFFFFFF),
    ink: Color(0xFF2E343E),
    north: Color(0xFFE5484D),
    location: Color(0xFF1477E8),
    stale: Color(0xFF8A919E),
    shadow: Color(0x40202838),
  );

  /// On the built in style by night, and on any dark map.
  static const dark = VmapControlLook(
    surface: Color(0xFF3D4A6B),
    ink: Color(0xFFE4E9F5),
    north: Color(0xFFFF7A70),
    location: Color(0xFF58A6FF),
    stale: Color(0xFF7F8AA3),
    shadow: Color(0x80060A14),
  );

  /// Behind the compass, and around the scale bar's lines and letters.
  final Color surface;

  /// The scale bar and its letters, and the needle's southern half.
  final Color ink;

  /// The needle's northern half.
  final Color north;

  /// The user's place, the way they face and how sure it is.
  final Color location;

  /// The user's place once no position has come for a while.
  final Color stale;

  /// Under the compass and the user's place.
  final Color shadow;

  @override
  bool operator ==(Object other) =>
      other is VmapControlLook &&
      other.surface == surface &&
      other.ink == ink &&
      other.north == north &&
      other.location == location &&
      other.stale == stale &&
      other.shadow == shadow;

  @override
  int get hashCode => Object.hash(surface, ink, north, location, stale, shadow);
}

/// Builds a control again when the map turns from light to dark, with the
/// [look] given or the one that suits the map's background.
class ControlLookBuilder extends StatefulWidget {
  const ControlLookBuilder({
    required this.controller,
    required this.look,
    required this.builder,
    super.key,
  });

  final VmapController controller;
  final VmapControlLook? look;

  /// Given what draws the map too, once there is a map.
  final Widget Function(
    BuildContext context,
    VmapControlLook look,
    VmapEngine? engine,
  )
  builder;

  @override
  State<ControlLookBuilder> createState() => _ControlLookBuilderState();
}

class _ControlLookBuilderState extends State<ControlLookBuilder> {
  VmapEngine? _engine;
  bool _dark = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_attach);
    _attach();
    // The map may be built after its controls are.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted) _attach();
    });
  }

  @override
  void didUpdateWidget(ControlLookBuilder old) {
    super.didUpdateWidget(old);
    if (identical(old.controller, widget.controller)) return;
    old.controller.removeListener(_attach);
    widget.controller.addListener(_attach);
    _attach();
  }

  @override
  void dispose() {
    widget.controller.removeListener(_attach);
    _engine?.removeListener(_read);
    super.dispose();
  }

  void _attach() {
    final engine = widget.controller.engine;
    if (identical(engine, _engine)) return;
    _engine?.removeListener(_read);
    _engine = engine?..addListener(_read);
    if (!_read()) _changed();
  }

  bool _read() {
    final background = _engine?.backgroundColor;
    if (background == null) return false;
    final dark = background.computeLuminance() < 0.2;
    if (dark == _dark) return false;
    _dark = dark;
    _changed();
    return true;
  }

  void _changed() {
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    } else {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) => widget.builder(
    context,
    widget.look ?? (_dark ? VmapControlLook.dark : VmapControlLook.light),
    _engine,
  );
}
