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

/// What a browser never draws with, so its bundle has the names alone.
const notOnTheWeb = {'MapPlainVertex', 'MapPlainFragment'};

/// Format 3, of Flutter 3.52, adds to 2 what compute shaders alone have.
const _formats = {2, 3};

/// [bundle] with its shaders in [languages] alone, those named in [without] in
/// none, or [bundle] as it is when it has a format this package does not know.
Uint8List cutShaderBundle(
  Uint8List bundle,
  Set<ShaderLanguage> languages, {
  Set<String> without = const {},
}) {
  final whole = ShaderBundle(bundle);
  if (!_formats.contains(whole.formatVersion)) return bundle;
  BackendShaderObjectBuilder? kept(ShaderLanguage language, BackendShader? s) =>
      s == null || !languages.contains(language) ? null : _copy(s);
  return ShaderBundleObjectBuilder(
    formatVersion: whole.formatVersion,
    shaders: [
      for (final shader in whole.shaders!)
        if (without.contains(shader.name))
          ShaderObjectBuilder(name: shader.name)
        else
          ShaderObjectBuilder(
            name: shader.name,
            metalIos: kept(ShaderLanguage.metalIos, shader.metalIos),
            metalDesktop: kept(
              ShaderLanguage.metalDesktop,
              shader.metalDesktop,
            ),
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
      inputs: shader.inputs?.map(_input).toList(),
      uniformStructs: shader.uniformStructs?.map(_struct).toList(),
      uniformTextures: shader.uniformTextures?.map(_texture).toList(),
      shader: shader.shader,
    );

ShaderInputObjectBuilder _input(ShaderInput input) => ShaderInputObjectBuilder(
  name: input.name,
  location: input.location,
  $set: input.$set,
  binding: input.binding,
  type: input.type,
  bitWidth: input.bitWidth,
  vecSize: input.vecSize,
  columns: input.columns,
  offset: input.offset,
);

ShaderUniformStructObjectBuilder _struct(ShaderUniformStruct struct) =>
    ShaderUniformStructObjectBuilder(
      name: struct.name,
      extRes0: struct.extRes0,
      $set: struct.$set,
      binding: struct.binding,
      sizeInBytes: struct.sizeInBytes,
      fields: struct.fields?.map(_field).toList(),
    );

ShaderUniformStructFieldObjectBuilder _field(ShaderUniformStructField field) =>
    ShaderUniformStructFieldObjectBuilder(
      name: field.name,
      type: field.type,
      offsetInBytes: field.offsetInBytes,
      elementSizeInBytes: field.elementSizeInBytes,
      totalSizeInBytes: field.totalSizeInBytes,
      arrayElements: field.arrayElements,
      vecSize: field.vecSize,
      columns: field.columns,
    );

ShaderUniformTextureObjectBuilder _texture(ShaderUniformTexture texture) =>
    ShaderUniformTextureObjectBuilder(
      name: texture.name,
      extRes0: texture.extRes0,
      $set: texture.$set,
      binding: texture.binding,
    );
