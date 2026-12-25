import 'dart:async';
import 'dart:collection';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'types.dart';

export 'types.dart';

/// Whether this platform has a file system to keep tiles in.
const bool hasFiles = true;

class Net {
  Net({String userAgent = 'vmap', this.perHost})
    : _client = HttpClient()
        ..userAgent = userAgent
        ..connectionTimeout = const Duration(seconds: 10);

  final HttpClient _client;

  /// The most requests to one host at a time. Kept here rather than by
  /// [HttpClient], where a connection that hangs as it opens never gives
  /// its place back.
  final int? perHost;
  final Map<String, _Host> _hosts = {};

  /// Calls off each request under way.
  final Set<void Function(Object error)> _open = {};
  bool _closed = false;

  /// Fetches [url]. The request is aborted when [cancel] is cancelled, or
  /// when connecting or answering takes longer than [timeout].
  Future<Reply> get(
    String url,
    Map<String, String> headers, {
    Duration timeout = const Duration(seconds: 20),
    Cancel? cancel,
  }) async {
    if (cancel?.cancelled ?? false) throw const Cancelled();
    if (_closed) throw const HttpException('The client is closed');
    final uri = Uri.parse(url);
    final aborted = Completer<Never>()..future.ignore();
    Object? failure;
    HttpClientRequest? request;
    void abort(Object error) {
      if (failure != null) return;
      failure = error;
      request?.abort(error);
      aborted.completeError(error, StackTrace.current);
    }

    Timer? timer;
    void rearm() {
      timer?.cancel();
      timer = Timer(
        timeout,
        () => abort(TimeoutException('No answer from $url', timeout)),
      );
    }

    Future<Reply> fetch() async {
      final opened = request = await _client.getUrl(uri);
      if (failure case final error?) {
        opened
          ..done.ignore()
          ..abort(error);
        throw error;
      }
      rearm();
      headers.forEach(opened.headers.set);
      final response = await opened.close();
      final builder = BytesBuilder(copy: false);
      await response.forEach(builder.add);
      return Reply(response.statusCode, builder.takeBytes());
    }

    _open.add(abort);
    cancel?.onCancel(() => abort(const Cancelled()));
    final host = perHost == null
        ? null
        : _hosts['${uri.scheme}://${uri.authority}'] ??= _Host(perHost!);
    final place = host?.enter();
    try {
      if (place != null) await Future.any([place.future, aborted.future]);
      rearm();
      return await Future.any([fetch(), aborted.future]);
    } catch (_) {
      if (failure case final error?) throw error;
      rethrow;
    } finally {
      timer?.cancel();
      _open.remove(abort);
      if (place != null) host!.leave(place);
    }
  }

  void close() {
    _closed = true;
    for (final abort in _open.toList()) {
      abort(const HttpException('The client was closed'));
    }
    _client.close(force: true);
  }
}

/// The places for requests to one host, given out in turn.
class _Host {
  _Host(this.places);

  final int places;
  final Set<Completer<void>> _in = {};
  final Queue<Completer<void>> _waiting = Queue();

  /// Asks for a place, had once the answer completes.
  Completer<void> enter() {
    final place = Completer<void>();
    _waiting.add(place);
    _admit();
    return place;
  }

  void leave(Completer<void> place) {
    if (!_in.remove(place)) _waiting.remove(place);
    _admit();
  }

  void _admit() {
    while (_in.length < places && _waiting.isNotEmpty) {
      final next = _waiting.removeFirst();
      _in.add(next);
      next.complete();
    }
  }
}

bool fileExists(String path) => File(path).existsSync();

Future<Uint8List> readFile(String path) => File(path).readAsBytes();

int _writes = 0;

/// Writes [bytes] at [path], whole or not at all: an app stopped half way
/// through leaves no cut off file to be read as a tile or a style later.
Future<void> writeFile(String path, List<int> bytes) async {
  await File(path).parent.create(recursive: true);
  final part = File('$path.${Isolate.current.hashCode}-${_writes++}.part');
  try {
    await part.writeAsBytes(bytes);
    await part.rename(path);
  } on FileSystemException {
    await deleteFile(part.path);
    rethrow;
  }
}

/// Deletes the file at [path], if there is one.
Future<void> deleteFile(String path) async {
  try {
    await File(path).delete();
  } on FileSystemException catch (_) {}
}

/// Deletes the entries of [directory] whose name [mine] says yes to.
Future<void> deleteCached(
  String directory,
  bool Function(String name) mine,
) async {
  final List<FileSystemEntity> entries;
  try {
    entries = await Directory(directory).list().toList();
  } on FileSystemException {
    return;
  }
  for (final entry in entries) {
    final name = entry.uri.pathSegments.lastWhere((s) => s.isNotEmpty);
    if (!mine(name)) continue;
    // A folder a tile is written into meanwhile is left with that tile, and
    // the rest still go.
    try {
      await entry.delete(recursive: true);
    } on FileSystemException catch (_) {}
  }
}

/// Reads pieces of a file on this device.
class FileSlices {
  FileSlices(this.path);

  final String path;
  RandomAccessFile? _file;

  Future<Uint8List> read(int offset, int length) async {
    // Tile workers overlap requests. Keep the seek and read together so
    // another request cannot move this handle's cursor between them.
    final file = _file ??= File(path).openSync();
    file.setPositionSync(offset);
    return file.readSync(length);
  }

  void close() {
    _file?.closeSync();
    _file = null;
  }
}

Future<Uint8List> gunzip(Uint8List bytes) async =>
    Uint8List.fromList(gzip.decode(bytes));

/// Labels are drawn into images once and the images drawn every frame.
const bool directLabels = false;

/// Shader programs compile where they are drawn with.
const bool rasterizesOnOwnThread = false;

/// The image to make a shader of.
ui.Image forShader(ui.Image image) => image;

/// An image of [pixels], premultiplied RGBA rows [width] wide. [readable]
/// is for a browser, see [imagePixels].
///
/// Not `ui.decodeImageFromPixels`: it drops a failed decode, which Impeller
/// gives when the GPU refuses the upload, as an error no caller can catch,
/// and its callback then never runs.
Future<ui.Image> imageFromRgba(
  Uint8List pixels,
  int width,
  int height, {
  bool readable = false,
}) async {
  final buffer = await ui.ImmutableBuffer.fromUint8List(pixels);
  final descriptor = ui.ImageDescriptor.raw(
    buffer,
    width: width,
    height: height,
    pixelFormat: ui.PixelFormat.rgba8888,
  );
  try {
    final codec = await descriptor.instantiateCodec();
    try {
      return (await codec.getNextFrame()).image;
    } finally {
      codec.dispose();
    }
  } finally {
    descriptor.dispose();
    buffer.dispose();
  }
}

/// Notes the encoded [bytes] [image] was decoded from; only a browser needs
/// them, see [imagePixels].
void decodedFrom(ui.Image image, Uint8List bytes) {}

/// Notes that [image], [width] by [height], is [parts] drawn at their
/// places; only a browser needs them, see [imagePixels].
void composedOf(
  ui.Image image,
  int width,
  int height,
  List<(ui.Image, int, int)> parts,
) {}

/// [image]'s premultiplied RGBA pixels.
Future<ByteData?> imagePixels(ui.Image image) => image.toByteData();

/// Null: only a browser has an image's pixels at hand.
ByteData? imagePixelsNow(ui.Image image) => null;

/// Runs [work] off the UI thread where the platform can.
Future<T> runAside<T>(T Function() work) => Isolate.run(work);

/// Wraps a buffer so it moves to another isolate without a copy.
Object pack(TypedData data) => TransferableTypedData.fromList([data]);

Float32List unpackFloats(Object packed) =>
    (packed as TransferableTypedData).materialize().asFloat32List();

Uint16List unpackShorts(Object packed) =>
    (packed as TransferableTypedData).materialize().asUint16List();

/// Indices of [size] bytes each, 2 or 4.
TypedDataList<int> unpackIndices(Object packed, int size) {
  final bytes = (packed as TransferableTypedData).materialize();
  return size == 2 ? bytes.asUint16List() : bytes.asUint32List();
}

Uint8List unpackBytes(Object packed) =>
    (packed as TransferableTypedData).materialize().asUint8List();

/// [list] itself: a list from another isolate is already in Dart's memory.
Float32List ownFloats(Float32List list) => list;

/// As [ownFloats], for ints.
Int32List ownInts(Int32List list) => list;

class Worker {
  Worker._(this._isolate, this._inbox, this._port);

  final Isolate _isolate;
  final ReceivePort _inbox;
  final SendPort _port;

  /// Only a browser's page can start workers before the map does.
  bool get ahead => false;

  void send(Object? message) => _port.send(message);

  void close() {
    _inbox.close();
    _isolate.kill(priority: Isolate.immediate);
  }
}

/// Only a browser needs a script to build tiles off its one thread.
const String? defaultWorkerScript = null;

/// The script a browser builds tiles and draws glyphs in; unused here.
String? workerScript;

/// A raster of premultiplied [rgba] pixels made ready to go to the page.
Future<Object> rasterForPage(Uint8List rgba, int width, int height) async =>
    pack(rgba);

/// The image of a raster from [rasterForPage]. [readable] is for a
/// browser, see [imagePixels].
Future<ui.Image> imageFromRaster(
  Object raster,
  int width,
  int height, {
  bool readable = false,
}) => imageFromRgba(unpackBytes(raster), width, height);

/// For a browser only: an isolate starts without a script to load.
void prepareWorkers(int count, String? script) {}

/// Starts [body] on an isolate of its own. It must be a top level function.
/// [script] is for a browser only.
Future<Worker> startWorker(
  WorkerBody body,
  List<Object?> init,
  void Function(Object? message) onMessage, {
  String? script,
  String? debugName,
}) async {
  final inbox = ReceivePort();
  final isolate = await Isolate.spawn(_run, [
    inbox.sendPort,
    body,
    init,
  ], debugName: debugName);
  final ready = Completer<SendPort>();
  inbox.listen((message) {
    if (message is SendPort) {
      ready.complete(message);
    } else {
      onMessage(message);
    }
  });
  return Worker._(isolate, inbox, await ready.future);
}

Future<void> _run(List<Object?> args) async {
  final out = args[0]! as SendPort;
  final inbox = ReceivePort();
  out.send(inbox.sendPort);
  await (args[1]! as WorkerBody)(args[2]! as List<Object?>, out.send, inbox);
}
