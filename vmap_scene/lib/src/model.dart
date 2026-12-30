import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'gltf.dart';

/// A glTF 2.0 model, as a `.glb` or `.gltf` file.
///
/// One metre in the file is one metre on the map. The file's up is up, and
/// its front, the side glTF calls +Z, looks along the heading it is given.
class VmapModel {
  /// A file among the app's assets, with the files it names beside it. Of
  /// [package]'s assets where that is given.
  VmapModel.asset(
    String asset, {
    String? package,
    AssetBundle? bundle,
    this.maxTextureSize = 1024,
    this.animations,
    this.tinted,
  }) : name = asset,
       _read = (() => _load(bundle, _key(asset, package))),
       _resolve = ((uri) =>
           _load(bundle, _key(Uri.parse(asset).resolve(uri).path, package)));

  /// A file that [read] gives, from the network or a disk. [resolve] gives a
  /// file that a `.gltf` names, by the name it has there; a `.glb` holds
  /// everything and needs none. [name] tells it apart in an error.
  VmapModel.from(
    this._read, {
    Future<Uint8List> Function(String uri)? resolve,
    this.name = 'model',
    this.maxTextureSize = 1024,
    this.animations,
    this.tinted,
  }) : _resolve =
           resolve ??
           ((uri) => throw FormatException('no way was given to fetch $uri'));

  final String name;

  /// The most pixels a texture is wide or high. A larger one is made smaller
  /// as it is read: a car on a map is seldom larger than that on the screen.
  final int maxTextureSize;

  /// The names of the animations to read. All of them where this is null; with
  /// an empty set the model is drawn as one that has none, a little cheaper.
  final Set<String>? animations;

  /// The names of the materials that a place's tint colours, as a car's paint
  /// and not its windows. All of them where this is null.
  final Set<String>? tinted;

  final Future<Uint8List> Function() _read;
  final Future<Uint8List> Function(String uri) _resolve;

  static String _key(String asset, String? package) =>
      package == null ? asset : 'packages/$package/$asset';

  static Future<Uint8List> _load(AssetBundle? bundle, String key) async =>
      Uint8List.sublistView(await (bundle ?? rootBundle).load(key));
}

/// What a model that cannot be drawn is reported as, through the map's
/// `onError`.
class VmapModelException implements Exception {
  VmapModelException(this.name, this.cause);

  /// [VmapModel.name].
  final String name;
  final Object cause;

  @override
  String toString() =>
      'VmapModelException: $name cannot be drawn: '
      '${cause is FormatException ? (cause as FormatException).message : cause}';
}

/// A picture with each smaller size of it, as the GPU takes them.
typedef Pixels = ({int width, int height, List<Uint8List> levels});

/// Reads [model] and the pictures it wears.
@internal
Future<(Model, List<Pixels>)> readModel(VmapModel model) async {
  try {
    final file = await openGltf(await model._read(), model._resolve);
    final built = await compute(_build, (file, model.animations, model.tinted));
    return (
      built,
      await Future.wait([
        for (final picture in built.pictures)
          _shaded(picture, model.maxTextureSize),
      ]),
    );
  } catch (error) {
    throw VmapModelException(model.name, error);
  }
}

Model _build((GltfFile, Set<String>?, Set<String>?) from) =>
    GltfFile.build(from.$1, clips: from.$2, tinted: from.$3);

Future<Pixels> _shaded(ModelPicture picture, int most) async {
  final (:file, :shade) = picture;
  final (pixels, width, height) = await _pixels(file ?? shade!, most);
  if (shade != null) {
    final (shades, _, _) = file == null
        ? (pixels, width, height)
        : await _pixels(shade, most, size: (width, height));
    for (var i = 0; i < pixels.length; i += 4) {
      pixels[i] = shades[i];
      if (file == null) pixels[i + 1] = pixels[i + 2] = 255;
    }
  }
  return (width: width, height: height, levels: smaller(pixels, width, height));
}

Future<(Uint8List, int, int)> _pixels(
  Uint8List file,
  int most, {
  (int, int)? size,
}) async {
  final buffer = await ui.ImmutableBuffer.fromUint8List(file);
  final codec = await ui.instantiateImageCodecWithSize(
    buffer,
    getTargetSize: (width, height) {
      if (size case (final width, final height)) {
        return ui.TargetImageSize(width: width, height: height);
      }
      final scale = math.min(1, most / math.max(width, height));
      return ui.TargetImageSize(
        width: math.max(1, (width * scale).round()),
        height: math.max(1, (height * scale).round()),
      );
    },
  );
  final decoded = (await codec.getNextFrame()).image;
  codec.dispose();
  final width = decoded.width, height = decoded.height;
  // Impeller stops the GPU to read a decoded image, but not one it drew.
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawImage(
    decoded,
    ui.Offset.zero,
    ui.Paint()
      ..blendMode = ui.BlendMode.src
      ..isAntiAlias = false,
  );
  final picture = recorder.endRecording();
  final image = await picture.toImage(width, height);
  picture.dispose();
  decoded.dispose();
  final bytes = await image.toByteData(
    format: ui.ImageByteFormat.rawStraightRgba,
  );
  image.dispose();
  return (Uint8List.sublistView(bytes!), width, height);
}

/// [pixels] and each half of it down to a side of one.
@visibleForTesting
List<Uint8List> smaller(Uint8List pixels, int width, int height) {
  final levels = [pixels];
  while (width > 1 && height > 1) {
    final from = levels.last;
    final w = width >> 1, h = height >> 1;
    final to = Uint8List(w * h * 4);
    for (var y = 0, o = 0; y < h; y++) {
      var a = y * 2 * width * 4;
      var b = a + width * 4;
      for (var x = 0; x < w; x++, a += 8, b += 8) {
        for (var c = 0; c < 4; c++, o++) {
          to[o] =
              (from[a + c] +
                  from[a + 4 + c] +
                  from[b + c] +
                  from[b + 4 + c] +
                  2) >>
              2;
        }
      }
    }
    levels.add(to);
    width = w;
    height = h;
  }
  return levels;
}
