import 'dart:io';

import 'package:flutter_gpu_shaders/build.dart';
import 'package:hooks/hooks.dart';
import 'package:vmap/src/gpu/shader_bundle_cut.dart';

void main(List<String> args) async {
  await build(args, (input, output) async {
    final built = await buildShaderBundleJson(
      buildInput: input,
      buildOutput: output,
      manifestFileName: 'shaders/gpu/vmap_gpu.shaderbundle.json',
    );
    final whole = await File.fromUri(built.outputFile).readAsBytes();
    for (final (name, languages) in shippedBundles) {
      await File.fromUri(built.outputFile.resolve(name)).writeAsBytes(
        cutShaderBundle(
          whole,
          languages,
          without: name == webBundle ? notOnTheWeb : const {},
        ),
      );
    }
  });
}
