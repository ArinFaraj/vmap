import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/gpu/gpu_shim/web/shader_bundle_generated.dart';
import 'package:vmap/src/gpu/shader_bundle_cut.dart';

ShaderBundle _read(String name) =>
    ShaderBundle(File('build/shaderbundles/$name').readAsBytesSync());

Map<ShaderLanguage, BackendShader?> _texts(Shader shader) => {
  ShaderLanguage.metalIos: shader.metalIos,
  ShaderLanguage.metalDesktop: shader.metalDesktop,
  ShaderLanguage.openglEs: shader.openglEs,
  ShaderLanguage.vulkan: shader.vulkan,
};

void main() {
  for (final (name, languages) in shippedBundles) {
    test('$name holds what its platforms draw with, unchanged', () {
      final whole = _read('vmap_gpu.shaderbundle').shaders!;
      final cut = _read(name).shaders!;
      expect(cut.length, whole.length);
      for (final (i, shader) in cut.indexed) {
        expect(shader.name, whole[i].name);
        expect(shader.openglDesktop, isNull);
        final before = _texts(whole[i]);
        if (name == webBundle && notOnTheWeb.contains(shader.name)) {
          expect(_texts(shader).values, everyElement(isNull));
          continue;
        }
        _texts(shader).forEach((language, text) {
          if (!languages.contains(language)) return expect(text, isNull);
          expect('$text', '${before[language]}');
          expect(text!.shader, before[language]!.shader);
        });
      }
    });
  }

  test('a bundle of a format not known is left whole', () {
    final bundle = ShaderBundleObjectBuilder(
      shaders: [ShaderObjectBuilder(name: 'A')],
      formatVersion: 99,
    ).toBytes('IPSB');
    expect(cutShaderBundle(bundle, {}), same(bundle));
  });

  test('a page loads no more than 60 KB of shaders', () {
    final web = File('build/shaderbundles/$webBundle').readAsBytesSync();
    expect(gzip.encode(web).length, lessThan(60000));
  });
}
