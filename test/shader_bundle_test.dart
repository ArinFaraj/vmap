import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/gpu/gpu_shim/web/shader_bundle_generated.dart';
import 'package:vmap/src/gpu/shader_bundle_cut.dart';
import 'package:vmap/src/gpu/shader_bundle_stamp.dart';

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

  test('bundles are built again once a source or a bundle changes', () {
    final folder = Directory.systemTemp.createTempSync('vmap-stamp');
    addTearDown(() => folder.deleteSync(recursive: true));
    File file(String name, String text) =>
        File('${folder.path}/$name')..writeAsStringSync(text);
    final source = file('map.frag', 'one'), bundle = file('bundle', 'made');
    final stamp = ShaderBundleStamp(folder);
    bool holds() => stamp.holds([source], [bundle]);

    expect(holds(), isFalse);
    stamp.write([source], [bundle]);
    expect(holds(), isTrue);
    final time = stamp.file.lastModifiedSync();
    expect(time.isBefore(DateTime(2010)), isTrue);

    source.writeAsStringSync('two');
    expect(holds(), isFalse);
    stamp.write([source], [bundle]);
    expect(holds(), isTrue);
    expect(stamp.file.lastModifiedSync(), isNot(time));

    bundle.writeAsStringSync('of others');
    expect(holds(), isFalse);
    bundle.deleteSync();
    expect(holds(), isFalse);
  });

  test('a bundle of a format not known is left whole', () {
    final bundle = ShaderBundleObjectBuilder(
      shaders: [ShaderObjectBuilder(name: 'A')],
      formatVersion: 99,
    ).toBytes('IPSB');
    expect(cutShaderBundle(bundle, {}), same(bundle));
  });

  test('a page loads no more than 61 KB of shaders', () {
    final web = File('build/shaderbundles/$webBundle').readAsBytesSync();
    expect(gzip.encode(web).length, lessThan(61000));
  });
}
