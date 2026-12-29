import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/tiles/gpu_geometry.dart';
import 'package:vmap/src/tiles/typed_buffer.dart';

class _Geometry extends GpuGeometry {
  _Geometry(GeometryWriter out) : super(out.takeVertices(), out.takeIndices()) {
    written = out;
  }
}

void main() {
  test('a list given back is written to by one buffer at a time', () {
    final first = DoubleBuffer(4096)..add(1);
    final list = first.data;
    first.release();
    expect(first.length, 0);
    final second = DoubleBuffer(4096)..add(2);
    final third = DoubleBuffer(4096)..add(3);
    expect(second.data, same(list));
    expect(third.data, isNot(same(list)));
    first.add4(4, 5, 6, 7);
    expect(first.toFloat64List(), [4, 5, 6, 7]);
    expect([second[0], third[0]], [2, 3]);
  });

  test('a buffer keeps its numbers as it grows into lists given back', () {
    final old = DoubleBuffer(1024);
    for (var i = 0; i < 20000; i++) {
      old.add(-1);
    }
    old.release();
    final a = DoubleBuffer(1024), b = DoubleBuffer(1024);
    for (var i = 0; i < 20000; i++) {
      a.add(i + 0.0);
      b.add(-i + 0.0);
    }
    expect(
      a.toFloat64List(),
      Float64List.fromList([for (var i = 0; i < 20000; i++) i + 0.0]),
    );
    expect(
      b.toFloat64List(),
      Float64List.fromList([for (var i = 0; i < 20000; i++) -i + 0.0]),
    );
  });

  test('lists given back stay under a limit, the last ones kept', () {
    final lists = [for (var i = 0; i < 10; i++) Spares.floats.take(1 << 20)];
    lists.forEach(Spares.floats.give);
    expect(Spares.bytes, lessThanOrEqualTo(Spares.mostBytes));
    expect(Spares.floats.take(1 << 20), same(lists.last));
    expect(Spares.doubles.take(1 << 19), isNot(anyOf(lists.map(same))));
  });

  test('geometry sent as a copy gives its lists back', () {
    final out = GeometryWriter(4, 2048, 4096)..add4(1, 2, 3, 4);
    final stream = _Geometry(out);
    final list = out.takeVertices().buffer;
    stream.sent();
    expect(stream.held, isFalse);
    expect(Spares.floats.take(8192).buffer == list, isTrue);
  });

  test('lists nobody takes are let go', () async {
    Spares.floats.give(Float32List(1 << 16));
    expect(Spares.bytes, greaterThan(0));
    await Future<void>.delayed(const Duration(milliseconds: 4500));
    expect(Spares.bytes, 0);
  });
}
