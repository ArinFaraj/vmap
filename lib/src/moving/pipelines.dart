import 'dart:typed_data';

import '../gpu/gpu_shim/gpu.dart' as gpu;
import 'route_line.dart';
import 'things.dart';

/// The pipelines of routes and moving things, each made when a map first has
/// one.
class MovingPipelines {
  MovingPipelines(this._shader);

  final gpu.Shader Function(String name) _shader;

  static const _corner = gpu.VertexBuffer(
    strideInBytes: 12,
    attributes: [
      gpu.VertexAttribute(name: 'corner', format: gpu.VertexFormat.float32x3),
    ],
  );

  static gpu.VertexBuffer _each(
    int stride,
    List<(String, gpu.VertexFormat, int)> attributes,
  ) => gpu.VertexBuffer(
    strideInBytes: stride,
    stepMode: gpu.VertexStepMode.instance,
    attributes: [
      for (final (name, format, offset) in attributes)
        gpu.VertexAttribute(name: name, format: format, offsetInBytes: offset),
    ],
  );

  late final gpu.Shader _routeVertex = _shader('RouteVertex');
  late final gpu.UniformSlot routeFrame = _routeVertex.getUniformSlot(
    'MoveFrame',
  );

  /// A route's segments, one an instance: the points before it, at its start,
  /// at its end and after it are the same buffer at four offsets.
  late final gpu.RenderPipeline route = gpu.gpuContext.createRenderPipeline(
    _routeVertex,
    _shader('RouteFragment'),
    vertexLayout: gpu.VertexLayout(
      buffers: [
        _corner,
        _each(RouteRecords.bytes, const [
          ('before', gpu.VertexFormat.float32x3, 0),
        ]),
        _each(RouteRecords.bytes, const [
          ('start', gpu.VertexFormat.float32x4, 0),
          ('color', gpu.VertexFormat.float32, 16),
        ]),
        _each(RouteRecords.bytes, const [
          ('end', gpu.VertexFormat.float32x4, 0),
        ]),
        _each(RouteRecords.bytes, const [
          ('after', gpu.VertexFormat.float32x3, 0),
        ]),
      ],
    ),
  );

  late final gpu.Shader _thingVertex = _shader('ThingVertex');
  late final gpu.Shader _thingFragment = _shader('ThingFragment');
  late final gpu.UniformSlot thingFrame = _thingVertex.getUniformSlot(
        'MoveFrame',
      ),
      thingIcons = _thingVertex.getUniformSlot('MoveIcons'),
      thingAtlas = _thingFragment.getUniformSlot('icons');

  /// Moving things, one an instance, and the ground's height under each.
  late final gpu.RenderPipeline thing = gpu.gpuContext.createRenderPipeline(
    _thingVertex,
    _thingFragment,
    vertexLayout: gpu.VertexLayout(
      buffers: [
        _corner,
        _each(Things.bytes, const [
          ('leaves', gpu.VertexFormat.float32x4, 0),
          ('goes', gpu.VertexFormat.float32x4, 16),
          ('way', gpu.VertexFormat.float32x4, 32),
        ]),
        _each(4, const [('height', gpu.VertexFormat.float32, 0)]),
      ],
    ),
  );

  /// A segment's quad four times over: its border and its line, and both
  /// again where buildings hide them.
  late final gpu.DeviceBuffer _routeCorners = _quads(-1, 4);

  /// A picture's quad, and again where buildings hide it.
  late final gpu.DeviceBuffer _thingCorners = _quads(0, 2);

  gpu.BufferView routeQuad(int pass) => _quad(_routeCorners, pass);
  gpu.BufferView thingQuad(int pass) => _quad(_thingCorners, pass);

  static gpu.BufferView _quad(gpu.DeviceBuffer from, int pass) =>
      gpu.BufferView(from, offsetInBytes: pass * 72, lengthInBytes: 72);

  static gpu.DeviceBuffer _quads(double low, int passes) =>
      gpu.gpuContext.createDeviceBufferWithCopy(
        ByteData.sublistView(
          Float32List.fromList([
            for (var pass = 0.0; pass < passes; pass++)
              for (final (x, y) in [
                (0.0, low),
                (1.0, low),
                (1.0, 1.0),
                (0.0, low),
                (1.0, 1.0),
                (0.0, 1.0),
              ]) ...[x, y, pass],
          ]),
        ),
      );
}
