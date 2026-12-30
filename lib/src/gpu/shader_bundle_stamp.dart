import 'dart:io';
import 'dart:typed_data';

/// Tells the shader bundles in [folder] that were built from other sources
/// from those that need no building. The folder is one and the same for every
/// app that uses this copy of the package.
class ShaderBundleStamp {
  ShaderBundleStamp(this.folder);

  final Directory folder;

  File get file => File.fromUri(folder.uri.resolve('sources.stamp'));

  /// Runs [build] while no other build hook writes to [folder].
  Future<T> alone<T>(Future<T> Function() build) async {
    folder.createSync(recursive: true);
    final lock = File.fromUri(folder.uri.resolve('sources.lock'))
        .openSync(mode: FileMode.append);
    try {
      await lock.lock(FileLock.blockingExclusive);
      return await build();
    } finally {
      await lock.close();
    }
  }

  /// Whether the [bundles] are as [write] left them, for the same [sources].
  bool holds(Iterable<File> sources, Iterable<File> bundles) =>
      file.existsSync() &&
      bundles.every((bundle) => bundle.existsSync()) &&
      file.readAsStringSync() == _of(sources, bundles);

  void write(Iterable<File> sources, Iterable<File> bundles) {
    final text = _of(sources, bundles);
    file.writeAsStringSync(text);
    // A hook runs again when a file it depends on has another size or time,
    // and always when that file is younger than its last run: so the time is
    // an old one that goes with what the stamp says.
    file.setLastModifiedSync(
      DateTime.utc(2001).add(Duration(seconds: _hash(text.codeUnits) >>> 36)),
    );
  }

  String _of(Iterable<File> sources, Iterable<File> bundles) => [
    for (final file in [...sources, ...bundles])
      '${file.uri.pathSegments.last} ${_hash(file.readAsBytesSync())}\n',
  ].join();
}

/// The 64 bit FNV-1a hash of [bytes].
int _hash(List<int> bytes) {
  final data = bytes is Uint8List ? bytes : Uint8List.fromList(bytes);
  var hash = 0xcbf29ce484222325;
  for (var i = 0; i < data.length; i++) {
    hash = (hash ^ data[i]) * 0x100000001b3;
  }
  return hash;
}
