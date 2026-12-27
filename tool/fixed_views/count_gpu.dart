/// Writes a copy of the Flutter SDK's flutter_gpu package that counts what
/// is asked of it, for the fixed views to read as `gpuCounts`.
///
///     dart run tool/fixed_views/count_gpu.dart <flutter root> <out dir>
library;

import 'dart:io';

const _counted = <String, List<(String, List<String>)>>{
  'texture.dart': [
    (
      '  Texture._initialize(',
      [
        "_hold(this, '\${width}x\$height \${format.name} x\$sampleCount', "
            'width * height * sampleCount * layerCount * '
            'format.bytesPerBlock ~/ (format.blockWidth * format.blockHeight), '
            'passOnly: storageMode == StorageMode.deviceTransient);',
      ],
    ),
  ],
  'buffer.dart': [
    ('  DeviceBuffer._initialize(', ["_hold(this, 'buffers', sizeInBytes);"]),
    (
      '  DeviceBuffer._initializeWithHostData(',
      ["_hold(this, 'buffers', sizeInBytes);"],
    ),
    (
      '  bool overwrite(ByteData sourceBytes',
      ["_n('writes');", "_n('writeBytes', sourceBytes.lengthInBytes);"],
    ),
    (
      '  void flush({',
      ["_n('flushedBytes', lengthInBytes == -1 ? sizeInBytes : lengthInBytes);"],
    ),
  ],
  'context.dart': [
    (
      '  Texture createTexture(',
      [
        "_n('textures');",
        "_n('textureBytes', width * height * sampleCount * layerCount * "
            'format.bytesPerBlock ~/ (format.blockWidth * format.blockHeight));',
      ],
    ),
  ],
  'render_pass.dart': [
    ('  void bindPipeline(', ["_n('pipelineBinds');"]),
    ('  void bindVertexBuffer(', ["_n('vertexBinds');"]),
    ('  void bindIndexBuffer(', ["_n('indexBinds');"]),
    ('  void bindUniform(', ["_n('uniformBinds');"]),
    ('  void bindTexture(', ["_n('textureBinds');"]),
    (
      '  void draw(',
      ["_n('draws');", "_n('vertices', vertexCount * instanceCount);"],
    ),
    (
      '  void drawIndexed(',
      ["_n('draws');", "_n('indices', indexCount * instanceCount);"],
    ),
  ],
};

void main(List<String> args) {
  final [flutter, out] = args;
  final from = '$flutter/bin/cache/pkg/flutter_gpu';
  Directory('$out/lib/src').createSync(recursive: true);
  File('$from/pubspec.yaml').copySync('$out/pubspec.yaml');
  for (final file in Directory('$from/lib/src').listSync().whereType<File>()) {
    final name = file.uri.pathSegments.last;
    var text = file.readAsStringSync();
    for (final (method, lines)
        in _counted[name] ?? const <(String, List<String>)>[]) {
      text = _insert(text, name, method, lines);
    }
    File('$out/lib/src/$name').writeAsStringSync(text);
  }
  File('$out/lib/gpu.dart').writeAsStringSync('''
${File('$from/lib/gpu.dart').readAsStringSync()}
final Map<String, int> gpuCounts = {};
void _n(String what, [int by = 1]) =>
    gpuCounts[what] = (gpuCounts[what] ?? 0) + by;

final List<(WeakReference<Object>, String, int)> _made = [];
void _hold(Object it, String kind, int bytes, {bool passOnly = false}) => _made
    .add((WeakReference(it), passOnly ? '\$kind in passes' : kind, bytes));

/// The bytes of what is not collected yet, by kind: what lives only within a
/// pass, which mobile GPUs keep in tile memory, is named so.
Map<String, int> gpuHeld() {
  _made.removeWhere((one) => one.\$1.target == null);
  final held = <String, int>{};
  for (final (_, kind, bytes) in _made) {
    held[kind] = (held[kind] ?? 0) + bytes;
  }
  return held;
}
''');
}

/// [text] with [lines] put at the start of [method]'s body.
String _insert(String text, String file, String method, List<String> lines) {
  final at = text.indexOf(method);
  if (at < 0 || text.indexOf(method, at + 1) >= 0) {
    stderr.writeln('$file has no single "$method": flutter_gpu has changed.');
    exit(1);
  }
  var depth = 0;
  for (var i = text.indexOf('(', at); i < text.length; i++) {
    if (text[i] == '(') depth++;
    if (text[i] == ')') depth--;
    if (depth > 0) continue;
    final body = text.indexOf('{', i) + 1;
    return '${text.substring(0, body)}\n${lines.join('\n')}'
        '${text.substring(body)}';
  }
  throw StateError('no end to $method');
}
