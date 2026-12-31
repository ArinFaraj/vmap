import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:vmap/custom_layer.dart';
import 'package:vmap/vmap.dart' show LatLng;

import 'layer.dart';

/// Fading trails on the road, as vehicles leave behind them: under what drives
/// there, and hidden by the buildings before them.
///
/// Make one and keep it, and put it before the models in the map's
/// `customLayers`. All trails are one draw. They lie flat, at the height the
/// ground has at the first point of the first.
class VmapTrailLayer extends VmapCustomLayer {
  /// [trailsIn] is asked in each frame, as the frame is drawn, to add what is
  /// to be seen. It asks for no frames itself: [repaint] does.
  VmapTrailLayer({required this.trailsIn, super.before, super.repaint});

  final void Function(VmapCustomFrame frame, VmapTrails trails) trailsIn;

  final VmapTrails _trails = VmapTrails._();
  RenderPipeline? _pipeline;
  late UniformSlot _info;
  BufferView? _corners, _clip;

  /// Over the ground and under the shadows of the models, in metres.
  static const _lift = 0.03;

  @override
  Future<void> load() async {
    final bundle = VmapModelLayer.shaderBundle;
    final shaders = await loadShaderLibraryAsync(bundle);
    if (shaders == null) throw StateError('no shader bundle at $bundle');
    final vertex = shaders['TrailVertex'], fragment = shaders['TrailFragment'];
    if (vertex == null || fragment == null) {
      throw StateError('no trails in the shader bundle at $bundle');
    }
    _info = vertex.getUniformSlot('TrailInfo');
    _pipeline = gpuContext.createRenderPipeline(
      vertex,
      fragment,
      vertexLayout: const VertexLayout(
        buffers: [
          VertexBuffer(
            strideInBytes: VmapTrails._floats * 4,
            attributes: [
              VertexAttribute(name: 'at', format: VertexFormat.float32x3),
              VertexAttribute(
                name: 'color',
                format: VertexFormat.float32x4,
                offsetInBytes: 12,
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  bool get isWarm => _isWarm;
  bool _isWarm = false;

  /// Only while one is in view: elsewhere the map needs no smooth edges.
  @override
  bool get needsSamples => _corners != null;

  @override
  void prepare(VmapCustomFrame frame) {
    _corners = _clip = null;
    if (!_isWarm) {
      _isWarm = true;
      return frame.warmUp(
        (pass) => _drawStrip(
          pass,
          frame.uniform(ByteData(4 * VmapTrails._floats * 4)),
          frame.uniform(ByteData(16 * 4)),
          4,
        ),
      );
    }
    _trails._clear();
    trailsIn(frame, _trails);
    final from = _trails._from;
    if (from == null) return;
    final clip = frame.matrixAt(from, height: _lift);
    if (clip == null) return;
    _corners = frame.uniform(_trails._bytes);
    _clip = frame.uniform(
      ByteData.sublistView(Float32List.fromList(clip.storage)),
    );
  }

  @override
  void draw(VmapCustomFrame frame, RenderPass pass) {
    final corners = _corners, clip = _clip;
    if (corners == null || clip == null) return;
    _drawStrip(pass, corners, clip, _trails._count);
  }

  void _drawStrip(
    RenderPass pass,
    BufferView corners,
    BufferView clip,
    int count,
  ) => pass
    ..setDepthWriteEnable(false)
    ..setPrimitiveType(PrimitiveType.triangleStrip)
    ..bindPipeline(_pipeline!)
    ..bindVertexBuffer(corners)
    ..bindUniform(_info, clip)
    ..draw(count)
    ..setPrimitiveType(PrimitiveType.triangle);

  @override
  void unload() {
    _pipeline = _corners = null;
    _isWarm = false;
  }
}

/// What a [VmapTrailLayer] draws in a frame.
class VmapTrails {
  VmapTrails._();

  /// A corner: metres to the east and the north, and which side of the trail
  /// it is on; then its colour.
  static const _floats = 7;

  Float32List _data = Float32List(_floats * 256);
  int _count = 0;

  /// The place the metres are counted from, and where it lies on the map.
  LatLng? _from;
  double _fromX = 0, _fromY = 0, _metres = 0;

  ByteData get _bytes => ByteData.sublistView(_data, 0, _count * _floats);

  /// How many corners there are, those that carry the strip from one trail to
  /// the next included.
  int get corners => _count;

  void _clear() {
    _count = 0;
    _from = null;
  }

  /// Adds a trail through the first [count] of [points], of four numbers each:
  /// its place in Web Mercator, from 0 to 1 to the east and to the south; how
  /// opaque it is there, from 0 to 1; and how wide, in metres. [points] can be
  /// used again after this.
  void add(Float64List points, int count, ui.Color color) {
    if (count < 2) return;
    if (_from == null) {
      _fromX = points[0];
      _fromY = points[1];
      final north = math.pi * (1 - 2 * _fromY);
      final latitude = math.atan((math.exp(north) - math.exp(-north)) / 2);
      _from = LatLng(latitude * 180 / math.pi, (_fromX - 0.5) * 360);
      _metres = 40075016.68557849 * math.cos(latitude);
    }
    final needed = (_count + count * 2 + 2) * _floats;
    if (needed > _data.length) {
      _data = Float32List(needed * 2)..setAll(0, _data);
    }
    final joins = _count > 0;
    double east(int i) => (points[i * 4] - _fromX) * _metres;
    double north(int i) => (_fromY - points[i * 4 + 1]) * _metres;
    // The way it goes up to a point, and from there on.
    var inX = 0.0, inY = 0.0;
    for (var i = 0; i < count; i++) {
      final x = east(i), y = north(i);
      var outX = inX, outY = inY;
      if (i < count - 1) {
        final dx = east(i + 1) - x, dy = north(i + 1) - y;
        final length = math.sqrt(dx * dx + dy * dy);
        // Two points on one spot have no direction of their own.
        if (length > 1e-3) {
          outX = dx / length;
          outY = dy / length;
        }
      }
      if (i == 0) {
        inX = outX;
        inY = outY;
      }
      // Halfway the bend, and further out the sharper it is, though never a
      // spike.
      var acrossX = -(inY + outY), acrossY = inX + outX;
      final sum = math.sqrt(acrossX * acrossX + acrossY * acrossY);
      if (sum < 0.5) {
        // About turned: square to the way it goes on.
        acrossX = -outY;
        acrossY = outX;
      } else {
        final reach = math.min(2 / sum, 2.0) / sum;
        acrossX *= reach;
        acrossY *= reach;
      }
      final half = points[i * 4 + 3] / 2;
      final alpha = points[i * 4 + 2].clamp(0.0, 1.0) * color.a;
      final leftX = x + acrossX * half, leftY = y + acrossY * half;
      if (i == 0 && joins) {
        // Two corners on one spot carry the strip here without drawing.
        _data.setRange(
          _count * _floats,
          (_count + 1) * _floats,
          _data,
          (_count - 1) * _floats,
        );
        _count++;
        _corner(leftX, leftY, 1, color, alpha);
      }
      _corner(leftX, leftY, 1, color, alpha);
      _corner(x - acrossX * half, y - acrossY * half, -1, color, alpha);
      inX = outX;
      inY = outY;
    }
  }

  void _corner(double x, double y, double side, ui.Color color, double alpha) {
    final at = _count++ * _floats;
    _data
      ..[at] = x
      ..[at + 1] = y
      ..[at + 2] = side
      ..[at + 3] = color.r
      ..[at + 4] = color.g
      ..[at + 5] = color.b
      ..[at + 6] = alpha;
  }
}
