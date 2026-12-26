import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

import '../camera/view.dart';
import '../gpu/gpu_device.dart';
import '../gpu/gpu_shim/gpu.dart' as gpu;
import '../render/custom_layer.dart';

/// A custom layer of vmap's own, drawn with the map's shader bundle, whose
/// edges are smooth without multisampling.
abstract class MapLayer extends VmapCustomLayer {
  MapLayer({String? before}) : this._(Changes(), before);

  MapLayer._(Changes changes, String? before)
    : _changes = changes,
      super(before: before, repaint: changes);

  final Changes _changes;

  /// What the map draws with, set before [load].
  @internal
  late GpuDevice device;

  /// Whether something is on its way, and the next frame differs though
  /// nothing is changed until then.
  @internal
  bool get moving;

  /// Asks for a frame, once until it is drawn.
  @protected
  void changed() => _changes.tell();

  /// Notes that the frame asked for is being drawn.
  @protected
  void drawn() => _changes.told = false;
}

/// Tells a map that a layer changed.
class Changes extends ChangeNotifier {
  bool told = false;

  void tell() {
    if (told && hasListeners) return;
    told = hasListeners;
    notifyListeners();
  }
}

/// A layer that lies on the ground, so that raised ground wears it with the
/// style's flat layers.
abstract interface class LaidLayer {
  /// A number that changes when what the layer shows on [ground], in fractions
  /// of the world, does by a [pixel] of it.
  int stampOver(ui.Rect ground, double pixel);

  /// Draws what lies on [ground] into [pass] through [clip], from world pixels
  /// of [view] less [origin], [pixel] of which make one of the texture's.
  void drawOnGround(
    gpu.RenderPass pass,
    MapView view,
    ui.Offset origin,
    Float64List clip,
    ui.Rect ground,
    double pixel,
  );
}

/// The seconds a layer's motion runs by: the time of the frame being built, so
/// that what glides is where it belongs as the frame is shown, or a plain clock
/// outside of one.
class FrameClock {
  final Stopwatch _watch = Stopwatch()..start();
  double? _ahead;

  double read() {
    final plain = _watch.elapsedMicroseconds / 1e6;
    final frame = _frameTime();
    if (frame == null) return plain;
    var ahead = _ahead;
    if (ahead == null || (frame + ahead - plain).abs() > 0.1) {
      ahead = _ahead = plain - frame;
    }
    return frame + ahead;
  }

  static double? _frameTime() {
    final SchedulerBinding binding;
    try {
      binding = SchedulerBinding.instance;
    } catch (_) {
      return null;
    }
    return binding.schedulerPhase == SchedulerPhase.persistentCallbacks
        ? binding.currentSystemFrameTimeStamp.inMicroseconds / 1e6
        : null;
  }
}
