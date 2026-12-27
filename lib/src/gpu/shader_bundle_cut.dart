import 'dart:typed_data';

import 'gpu_shim/web/shader_bundle_generated.dart';

/// The languages a shader bundle holds each shader in.
enum ShaderLanguage { metalIos, metalDesktop, openglEs, vulkan }

/// The files the build hook writes, and what each platform's Flutter GPU reads
/// of them: `pubspec.yaml` gives each platform its own.
const shippedBundles = [
  (webBundle, {ShaderLanguage.openglEs}),
  (metalBundle, {ShaderLanguage.metalIos, ShaderLanguage.metalDesktop}),
  (vulkanBundle, {ShaderLanguage.vulkan, ShaderLanguage.openglEs}),
];
const webBundle = 'vmap_web.shaderbundle';
const metalBundle = 'vmap_metal.shaderbundle';
const vulkanBundle = 'vmap_vulkan.shaderbundle';

/// [bundle] with its shaders in [languages] alone, or [bundle] as it is when
/// it has a format this package does not know.
Uint8List cutShaderBundle(Uint8List bundle, Set<ShaderLanguage> languages) {
  final whole = ShaderBundle(bundle);
  if (whole.formatVersion != ShaderBundleFormatVersion.kVersion.value) {
    return bundle;
  }
  BackendShaderObjectBuilder? kept(ShaderLanguage language, BackendShader? s) =>
      s == null || !languages.contains(language) ? null : _copy(s);
  return ShaderBundleObjectBuilder(
    formatVersion: whole.formatVersion,
    shaders: [
      for (final shader in whole.shaders!)
        ShaderObjectBuilder(
          name: shader.name,
          metalIos: kept(ShaderLanguage.metalIos, shader.metalIos),
          metalDesktop: kept(ShaderLanguage.metalDesktop, shader.metalDesktop),
          openglEs: kept(ShaderLanguage.openglEs, shader.openglEs),
          vulkan: kept(ShaderLanguage.vulkan, shader.vulkan),
        ),
    ],
  ).toBytes('IPSB');
}

BackendShaderObjectBuilder _copy(BackendShader shader) =>
    BackendShaderObjectBuilder(
      stage: shader.stage,
      entrypoint: shader.entrypoint,
      inputs: [
        for (final input in shader.inputs ?? const <ShaderInput>[])
          ShaderInputObjectBuilder(
            name: input.name,
            location: input.location,
            $set: input.$set,
            binding: input.binding,
            type: input.type,
            bitWidth: input.bitWidth,
            vecSize: input.vecSize,
            columns: input.columns,
            offset: input.offset,
          ),
      ],
      uniformStructs: [
        for (final struct
            in shader.uniformStructs ?? const <ShaderUniformStruct>[])
          ShaderUniformStructObjectBuilder(
            name: struct.name,
            extRes0: struct.extRes0,
            $set: struct.$set,
            binding: struct.binding,
            sizeInBytes: struct.sizeInBytes,
            fields: [
              for (final field
                  in struct.fields ?? const <ShaderUniformStructField>[])
                ShaderUniformStructFieldObjectBuilder(
                  name: field.name,
                  type: field.type,
                  offsetInBytes: field.offsetInBytes,
                  elementSizeInBytes: field.elementSizeInBytes,
                  totalSizeInBytes: field.totalSizeInBytes,
                  arrayElements: field.arrayElements,
                  vecSize: field.vecSize,
                  columns: field.columns,
                ),
            ],
          ),
      ],
      uniformTextures: [
        for (final texture
            in shader.uniformTextures ?? const <ShaderUniformTexture>[])
          ShaderUniformTextureObjectBuilder(
            name: texture.name,
            extRes0: texture.extRes0,
            $set: texture.$set,
            binding: texture.binding,
          ),
      ],
      shader: shader.shader,
    );
