import 'dart:math';
import 'dart:typed_data';

import 'package:dart_earcut/dart_earcut.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/tiles/triangulate.dart';

void main() {
  test('a small polygon gets the triangles earcut gives it', () {
    final random = Random(1);
    for (var i = 0; i < 100000; i++) {
      final corners = 3 + random.nextInt(3), most = i.isEven ? 5 : 4096;
      final flat = Float64List.fromList([
        for (var c = 0; c < corners * 2; c++) random.nextInt(most).toDouble(),
      ]);
      expect(
        triangulate(flat, const []),
        Earcut.triangulateRaw(flat),
        reason: '$flat',
      );
    }
  });
}
