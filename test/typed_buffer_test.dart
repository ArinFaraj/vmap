import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/tiles/typed_buffer.dart';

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
}
