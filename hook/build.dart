import 'dart:io';

import 'package:flutter_gpu_shaders/build.dart';
import 'package:flutter_gpu_shaders/environment.dart';
import 'package:hooks/hooks.dart';
import 'package:vmap/src/gpu/shader_bundle_cut.dart';
import 'package:vmap/src/gpu/shader_bundle_stamp.dart';

const _manifest = 'shaders/gpu/vmap_gpu.shaderbundle.json';

void main(List<String> args) async {
  await build(args, (input, output) async {
    final root = input.packageRoot;
    final shaders = Directory.fromUri(root.resolve('shaders/gpu/'));
    final sources = [
      ...shaders.listSync().whereType<File>().toList()
        ..sort((a, b) => a.path.compareTo(b.path)),
      for (final code in const [
        'hook/build.dart',
        'lib/src/gpu/shader_bundle_cut.dart',
        'lib/src/gpu/shader_bundle_stamp.dart',
        'lib/src/gpu/gpu_shim/web/shader_bundle_generated.dart',
      ])
        File.fromUri(root.resolve(code)),
      File.fromUri(await findImpellerC()),
    ];
    final folder = Directory.fromUri(root.resolve('build/shaderbundles/'));
    final stamp = ShaderBundleStamp(folder);
    final whole = File.fromUri(folder.uri.resolve('vmap_gpu.shaderbundle'));
    final bundles = [
      whole,
      for (final (name, _) in shippedBundles)
        File.fromUri(folder.uri.resolve(name)),
    ];
    await stamp.alone(() async {
      if (stamp.holds(sources, bundles)) return;
      await buildShaderBundleJson(
        buildInput: input,
        buildOutput: output,
        manifestFileName: _manifest,
      );
      final bytes = await whole.readAsBytes();
      for (final (name, languages) in shippedBundles) {
        await File.fromUri(folder.uri.resolve(name)).writeAsBytes(
          cutShaderBundle(
            bytes,
            languages,
            without: name == webBundle ? notOnTheWeb : const {},
          ),
        );
      }
      stamp.write(sources, bundles);
    });
    output.dependencies.addAll([
      shaders.uri,
      for (final source in sources) source.uri,
      stamp.file.uri,
    ]);
  });
}
