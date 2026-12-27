@Tags(['gpu'])
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap_scene/src/model.dart';
import 'package:vmap_scene/vmap_scene.dart';

import 'support/scene.dart';

/// Draws every glTF file under the folder SAMPLES names, a picture each into
/// the folder PICTURES names, and prints what became of it. PART=0/2 takes
/// the first half of them, and AT=0.4 shows each two fifths of the way through
/// its first animation.
void main() {
  final folder = Platform.environment['SAMPLES'];
  final (part, parts) = switch (Platform.environment['PART']?.split('/')) {
    [final a, final b] => (int.parse(a), int.parse(b)),
    _ => (0, 1),
  };
  final phase = double.tryParse(Platform.environment['AT'] ?? '');
  final files = folder == null
      ? const <File>[]
      : ([
          for (final entry in Directory(
            folder,
          ).listSync(recursive: true, followLinks: true))
            if (entry is File && RegExp(r'\.gl(b|tf)$').hasMatch(entry.path))
              entry,
        ]..sort((a, b) => a.path.compareTo(b.path)));

  test(
    'every sample is drawn or refused with a reason',
    skip: folder == null ? 'needs SAMPLES, a folder of glTF files' : false,
    timeout: Timeout.none,
    () async {
      await Scene.setUp();
      for (final (i, file) in files.indexed) {
        if (i % parts != part) continue;
        final name = file.path
            .substring(folder!.length)
            .replaceAll(RegExp('^/|/glTF-Binary|/glTF(?=/)'), '')
            .replaceAll('/', '_');
        final model = VmapModel.from(
          file.readAsBytes,
          resolve: (uri) =>
              File.fromUri(file.uri.resolve(Uri.encodeFull(uri))).readAsBytes(),
          name: name,
        );
        try {
          final clock = Stopwatch()..start();
          final (built, _) = await readModel(model);
          final took = clock.elapsedMilliseconds;
          final scale = 9 / built.radius;
          final scene = Scene(
            pitch: 72,
            zoom: 19.5,
            block: const [0, 0, 1, 0, 1, 1],
          );
          final layer = VmapModelLayer(
            model,
            places: [
              VmapModelPlace(
                placeAt(2048, 2048),
                heading: 155,
                scale: scale,
                height: 8 - built.middle.y * scale,
                animation: phase == null || built.motion == null
                    ? null
                    : VmapModelAnimation.at(phase),
              ),
            ],
          );
          await scene.paint([layer], save: name);
          scene.dispose();
          final corners = built.meshes.fold(
            0,
            (n, m) => n + m.vertices.length ~/ m.floats,
          );
          // ignore: avoid_print
          print(
            '${scene.errors.isEmpty ? 'DRAWN' : 'FAILED'} $name '
            '${built.meshes.length} parts, $corners corners, '
            '${built.pictures.length} pictures, $took ms, '
            '${built.motion?.clips.map((c) => '${c.name} ${c.steps}').join(' ') ?? ''} '
            '${scene.errors.join()} ${built.leftOut.isEmpty ? '' : 'WITHOUT ${built.leftOut.join(', ')}'}',
          );
        } catch (error) {
          // ignore: avoid_print
          print('REFUSED $error');
        }
      }
    },
  );
}
