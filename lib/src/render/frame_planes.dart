import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show listEquals;

import '../gpu/gpu_shim/shared/page_image.dart';
import 'noting_canvas.dart';

/// GPU images laid over each other as one page element, the whole moved
/// by [warp] and cut to the polygon [clip], both in the map's logical
/// pixels.
class GpuPlane {
  const GpuPlane(this.images, {this.warp, this.clip});

  final List<PageImage> images;

  /// A column-major 4x4 matrix, as `Canvas.transform` takes.
  final Float64List? warp;
  final List<ui.Offset>? clip;
}

/// One frame of the map as planes over each other, for the web, where
/// copying a GPU image into Flutter's renderer costs Safari about 50 ms:
/// a picture of what the canvas drew, a page element with the GPU's
/// images, the next picture, and so on. [pictures] has one more entry than
/// [gpu].
class FramePlanes {
  final List<ui.Picture> pictures = [];
  final List<GpuPlane> gpu = [];
  ui.PictureRecorder? _recorder;
  NotingCanvas? _canvas;

  /// What the pictures show, where all of it was drawn by [known], with a
  /// null after each picture but the last.
  List<Object?> _shows = [], _showed = [];
  bool _unknown = true, _wasUnknown = true;

  /// Whether the pictures look the same as the last frame's.
  bool get same => !_unknown && !_wasUnknown && listEquals(_shows, _showed);

  /// Draws by [draw] what looks the same whenever [what] is the same. A
  /// frame with anything drawn otherwise is taken to look like no other.
  void known(Object what, ui.VoidCallback draw) {
    final canvas = _canvas!, drew = canvas.drew;
    draw();
    canvas.drew = drew;
    _shows.add(what);
  }

  /// Shows the GPU plane at [index] as soon as it is handed over: Safari
  /// blanks a bitmap taken from a canvas that is drawn into again before
  /// the bitmap is shown.
  void Function(int index, GpuPlane plane)? onHand;

  /// Whether the page shows a frame later than it is handed it.
  bool waits = false;

  /// Whether the page takes a frame of this many GPU images. One it does
  /// not take is dropped whole, and the page keeps the one it shows.
  bool Function(int images)? takes;

  /// The ground the frame is cut to above the horizon, in logical pixels,
  /// which a GPU plane handed now is cut to too.
  List<ui.Offset>? clip;

  /// What is drawn next goes on this.
  ui.Canvas get canvas => _canvas!;

  /// Starts a frame, dropping the last one's planes.
  ui.Canvas begin() {
    pictures.clear();
    gpu.clear();
    final before = _showed..clear();
    _showed = _shows;
    _shows = before;
    _wasUnknown = _unknown;
    _unknown = false;
    clip = null;
    return _open();
  }

  ui.Canvas _open() {
    final recorder = _recorder = ui.PictureRecorder();
    return _canvas = NotingCanvas(ui.Canvas(recorder));
  }

  void _close() {
    final canvas = _canvas!;
    if (canvas.drew) _unknown = true;
    while (canvas.getSaveCount() > 1) {
      canvas.restore();
    }
    pictures.add(_recorder!.endRecording());
  }

  /// Ends the picture drawn so far and lays [images] over it, moved by
  /// [warp]; what is drawn next goes over them, on the canvas returned.
  ui.Canvas hand(List<PageImage> images, Float64List? warp) {
    _close();
    final plane = GpuPlane(images, warp: warp, clip: clip);
    onHand?.call(gpu.length, plane);
    gpu.add(plane);
    _shows.add(null);
    return _open();
  }

  /// Ends the frame's last picture.
  void end() => _close();
}
