import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Some phones and the Android emulator give a vertex shader 256 uniform
/// vectors, the least OpenGL ES 3 allows, and refuse to link one with more.
void main() {
  for (final file in Directory(
    'shaders/gpu',
  ).listSync().whereType<File>().where((file) => file.path.endsWith('.vert'))) {
    test('${file.uri.pathSegments.last} fits OpenGL ES', () {
      final source = file.readAsStringSync().replaceAll(RegExp('//.*'), '');
      var vectors = 0;
      for (final block in RegExp(
        r'uniform \w+ \{(.*?)\}',
        dotAll: true,
      ).allMatches(source)) {
        for (final field in RegExp(
          r'(\w+) \w+(?:\[(\d+)\])?;',
        ).allMatches(block[1]!)) {
          vectors +=
              const {'mat4': 4, 'vec4': 1}[field[1]]! *
              int.parse(field[2] ?? '1');
        }
      }
      expect(vectors, lessThanOrEqualTo(256));
    });
  }
}
