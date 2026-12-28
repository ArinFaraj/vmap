import 'dart:typed_data';

import 'gpu_shim/gpu.dart' as gpu;

/// Grid cells on a side of the ground every tile shares.
const _grid = 128;

const globeMainCount = _grid * _grid * 6, globeCapCount = _grid * 6;

gpu.DeviceBuffer globeGridCorners() {
  const side = _grid + 1;
  final out = Float32List((side * side + 2 * side) * 2);
  var o = 0;
  for (var j = 0; j <= _grid; j++) {
    for (var i = 0; i <= _grid; i++) {
      out
        ..[o++] = i / _grid
        ..[o++] = j / _grid;
    }
  }
  for (final pole in const [-1.0, 2.0]) {
    for (var i = 0; i <= _grid; i++) {
      out
        ..[o++] = i / _grid
        ..[o++] = pole;
    }
  }
  return gpu.gpuContext.createDeviceBufferWithCopy(ByteData.sublistView(out));
}

gpu.DeviceBuffer globeGridIndices() {
  const side = _grid + 1;
  final out = Uint16List(globeMainCount + 2 * globeCapCount);
  var o = 0;
  void quad(int a, int b, int c, int d) => out
    ..[o++] = a
    ..[o++] = c
    ..[o++] = d
    ..[o++] = a
    ..[o++] = d
    ..[o++] = b;
  for (var j = 0; j < _grid; j++) {
    for (var i = 0; i < _grid; i++) {
      final a = j * side + i;
      quad(a, a + 1, a + side, a + side + 1);
    }
  }
  const north = side * side, south = north + side;
  for (var i = 0; i < _grid; i++) {
    quad(north + i, north + i + 1, i, i + 1);
  }
  for (var i = 0; i < _grid; i++) {
    final edge = _grid * side + i;
    quad(edge, edge + 1, south + i, south + i + 1);
  }
  return gpu.gpuContext.createDeviceBufferWithCopy(ByteData.sublistView(out));
}

/// The ground every tile shares: a square of [cells] by [cells], with a skirt
/// hanging below its edge, and what reaches from its top and bottom edges to
/// the globe's poles.
class GroundGrid {
  GroundGrid(this.cells);

  final int cells;

  late final gpu.DeviceBuffer corners = _makeCorners();
  late final gpu.DeviceBuffer indices = _makeIndices();

  /// The indices of the square alone, which come first, and with its skirt.
  int get flatCount => cells * cells * 6;
  int get count => flatCount + 4 * cells * 6;

  /// The corners [count]'s indices name.
  int get vertexCount => (cells + 1) * (cells + 1) + 4 * cells;

  /// The indices of each pole's part, the north's first after [count].
  int get poleCount => cells * 3;

  /// The edge's corners, walking it round: top, right, bottom, left.
  List<(int, int)> get _edge => [
    for (var i = 0; i < cells; i++) (i, 0),
    for (var j = 0; j < cells; j++) (cells, j),
    for (var i = cells; i > 0; i--) (i, cells),
    for (var j = cells; j > 0; j--) (0, j),
  ];

  /// The grid's corners in rows, then a skirt corner under each corner of
  /// the edge.
  gpu.DeviceBuffer _makeCorners() {
    final edge = _edge;
    final out = Float32List(
      ((cells + 1) * (cells + 1) + edge.length + 2 * cells) * 2,
    );
    var o = 0;
    for (var j = 0; j <= cells; j++) {
      for (var i = 0; i <= cells; i++) {
        out
          ..[o++] = i / cells
          ..[o++] = j / cells;
      }
    }
    for (final (i, j) in edge) {
      out
        ..[o++] = 2 + i / cells
        ..[o++] = j / cells;
    }
    for (final pole in const [-1.0, 2.0]) {
      for (var i = 0; i < cells; i++) {
        out
          ..[o++] = (i + 0.5) / cells
          ..[o++] = pole;
      }
    }
    return gpu.gpuContext.createDeviceBufferWithCopy(ByteData.sublistView(out));
  }

  gpu.DeviceBuffer _makeIndices() {
    final out = Uint16List(count + 2 * poleCount);
    var o = 0;
    void quad(int a, int b, int c, int d) => out
      ..[o++] = a
      ..[o++] = c
      ..[o++] = d
      ..[o++] = a
      ..[o++] = d
      ..[o++] = b;
    for (var j = 0; j < cells; j++) {
      for (var i = 0; i < cells; i++) {
        final a = j * (cells + 1) + i;
        quad(a, a + 1, a + cells + 1, a + cells + 2);
      }
    }
    final edge = _edge;
    final skirts = (cells + 1) * (cells + 1);
    for (var k = 0; k < edge.length; k++) {
      final next = (k + 1) % edge.length;
      int top(int k) => edge[k].$2 * (cells + 1) + edge[k].$1;
      quad(top(next), top(k), skirts + next, skirts + k);
    }
    final poles = skirts + edge.length;
    for (var i = 0; i < cells; i++) {
      out
        ..[o++] = poles + i
        ..[o++] = i
        ..[o++] = i + 1;
    }
    for (var i = 0; i < cells; i++) {
      final low = cells * (cells + 1) + i;
      out
        ..[o++] = low
        ..[o++] = poles + cells + i
        ..[o++] = low + 1;
    }
    return gpu.gpuContext.createDeviceBufferWithCopy(ByteData.sublistView(out));
  }

  /// Binds the indices from [first] on.
  void bindIndices(gpu.RenderPass pass, int first, int count) =>
      pass.bindIndexBuffer(
        gpu.BufferView(
          indices,
          offsetInBytes: first * 2,
          lengthInBytes: count * 2,
        ),
        gpu.IndexType.int16,
      );

  void bind(gpu.RenderPass pass) => pass
    ..bindVertexBuffer(
      gpu.BufferView(
        corners,
        offsetInBytes: 0,
        lengthInBytes: corners.sizeInBytes,
      ),
    )
    ..bindIndexBuffer(
      gpu.BufferView(
        indices,
        offsetInBytes: 0,
        lengthInBytes: indices.sizeInBytes,
      ),
      gpu.IndexType.int16,
    );
}
