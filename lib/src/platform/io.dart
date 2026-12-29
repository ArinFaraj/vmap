import 'dart:async';
import 'dart:collection';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show listEquals, visibleForTesting;

import 'kept_files.dart';
import 'types.dart';

export 'types.dart';

/// Whether this platform has a file system to keep tiles in.
const bool hasFiles = true;

class Net {
  /// With a cache [directory], what a region downloaded into it holds stands
  /// in for a server that cannot be reached.
  Net({String userAgent = 'vmap', this.perHost, this.directory})
    : _client = HttpClient()
        ..userAgent = userAgent
        ..connectionTimeout = const Duration(seconds: 10);

  final HttpClient _client;
  final String? directory;

  /// How long a server has to answer for what a region holds as well.
  static const _patience = Duration(seconds: 3);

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
    final directory = this.directory;
    final kept = directory == null || headers.containsKey('range')
        ? null
        : RegionFiles(directory).file(url);
    if (kept == null || !fileExists(kept)) {
      return _get(url, headers, timeout: timeout, cancel: cancel);
    }
    try {
      final reply = await _get(
        url,
        headers,
        timeout: timeout < _patience ? timeout : _patience,
        cancel: cancel,
      );
      if (reply.status == 200) return reply;
    } on Cancelled {
      rethrow;
    } catch (_) {}
    return Reply(200, await readFile(kept));
  }

  Future<Reply> _get(
    String url,
    Map<String, String> headers, {
    required Duration timeout,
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
/// through leaves no cut off file to be read as a tile or a style later. A
/// device that loses its power may, unless [flush] waits for the disk.
Future<void> writeFile(
  String path,
  List<int> bytes, {
  bool flush = false,
}) async {
  await File(path).parent.create(recursive: true);
  final part = File('$path.${Isolate.current.hashCode}-${_writes++}.part');
  try {
    await part.writeAsBytes(bytes, flush: flush);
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

/// The size of the file at [path] and when it was written, or null where
/// there is none.
({int bytes, DateTime written})? fileStat(String path) {
  final stat = FileStat.statSync(path);
  return stat.type == FileSystemEntityType.file
      ? (bytes: stat.size, written: stat.modified)
      : null;
}

/// Notes that the file at [path] was used, for [trimFiles], when that was
/// last noted more than an hour ago.
Future<void> fileUsed(String path) async {
  try {
    final file = File(path);
    final now = DateTime.now();
    if (now.difference(await file.lastModified()).inHours > 0) {
      await file.setLastModified(now);
    }
  } on FileSystemException catch (_) {}
}

/// Keeps [trimFiles] from deleting the file at [path].
Future<void> pinFile(String path) async {
  try {
    await File(path).setLastModified(DateTime(2037));
  } on FileSystemException catch (_) {}
}

/// Deletes files of the folders in [directory] whose name [mine] says yes
/// to, those used longest ago first, until all that [mine] names takes at
/// most [bytes]. Files right in [directory] count and stay. Those of the
/// folders [last] names go after the others. Once over [bytes], it stops at
/// [to]. Returns what is left.
int trimFiles(
  String directory,
  int bytes, {
  required RegExp mine,
  required RegExp last,
  int? to,
}) {
  var total = 0;
  final files = <({File file, bool last, int size, int used})>[];
  final List<FileSystemEntity> entries;
  try {
    entries = Directory(directory).listSync(followLinks: false);
  } on FileSystemException {
    return 0;
  }
  final soon = DateTime.now().add(const Duration(days: 1));
  for (final entry in entries) {
    final name = entry.uri.pathSegments.lastWhere((s) => s.isNotEmpty);
    if (!mine.hasMatch(name)) continue;
    if (entry is! Directory) {
      total += FileStat.statSync(entry.path).size;
      continue;
    }
    final late = last.hasMatch(name);
    try {
      for (final f in entry.listSync(recursive: true, followLinks: false)) {
        if (f is! File) continue;
        final stat = f.statSync();
        if (stat.size < 0 || stat.modified.isAfter(soon)) continue;
        total += stat.size;
        files.add((
          file: f,
          last: late,
          size: stat.size,
          used: stat.modified.millisecondsSinceEpoch,
        ));
      }
    } on FileSystemException {
      continue;
    }
  }
  if (total <= bytes) return total;
  files.sort(
    (a, b) => a.last == b.last
        ? a.used.compareTo(b.used)
        : a.last
        ? 1
        : -1,
  );
  final emptied = <String>{};
  for (final f in files) {
    if (total <= (to ?? bytes)) break;
    try {
      f.file.deleteSync();
      emptied.add(f.file.parent.path);
      total -= f.size;
    } on FileSystemException catch (_) {}
  }
  emptied.forEach(deleteIfEmpty);
  return total;
}

/// Deletes the folder at [path] when nothing is in it.
void deleteIfEmpty(String path) {
  try {
    Directory(path).deleteSync();
  } on FileSystemException catch (_) {}
}

/// The names of the files right in the folder at [path].
List<String> filesIn(String path) {
  try {
    return [
      for (final f in Directory(path).listSync(followLinks: false))
        if (f is File) f.uri.pathSegments.last,
    ];
  } on FileSystemException {
    return const [];
  }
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

final GZipCodec _fast = GZipCodec(level: 4);

/// [bytes] packed for [gunzip].
Uint8List packedBytes(Uint8List bytes) =>
    Uint8List.fromList(_fast.encode(bytes));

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

/// A way to read an image's premultiplied RGBA pixels.
enum ImageReading {
  /// From a copy the raster thread draws. A GPU that can store what it draws
  /// compressed with a loss does so with this copy.
  drawn(_drawn),

  /// From a copy in floats, which no GPU compresses. It takes four times the
  /// memory while it is read.
  floats(_inFloats),

  /// From the image itself. Impeller makes another renderer for a decoded one,
  /// and lets go of it by waiting for all the GPU is doing while other threads
  /// submit to it: a stall, and a call Vulkan does not allow.
  direct(_direct);

  const ImageReading(this._read);

  final Future<ByteData?> Function(ui.Image image) _read;
}

/// The first way of [ImageReading] found to give every bit back on this GPU,
/// null until an image was read.
ImageReading? get imageReading => _reading;
ImageReading? _reading;

/// Has [imagePixels] find its way anew, with [drawn] and [floats] in place of
/// the first two.
@visibleForTesting
void readImagesAnew([
  Future<ByteData?> Function(ui.Image image)? drawn,
  Future<ByteData?> Function(ui.Image image)? floats,
]) {
  _reading = _finding = null;
  _refusals = 0;
  _drawnInTests = drawn;
  _floatsInTests = floats;
}

Future<ByteData?> Function(ui.Image image)? _drawnInTests, _floatsInTests;

/// [image]'s premultiplied RGBA pixels, to the bit: heights are read this way,
/// and one step of a height tile's first channel is 256 metres.
Future<ByteData?> imagePixels(ui.Image image) async =>
    (_reading ?? await (_finding ??= _findReading()))._read(image);

/// The one search for all the images that wait for it.
Future<ImageReading>? _finding;

/// How often floats were refused. A GPU short of memory refuses now and then,
/// one that cannot draw them always does.
int _refusals = 0;
const _mostRefusals = 3;

Future<ImageReading> _findReading() async {
  try {
    final found = await _exactReading();
    if (found != ImageReading.direct || _refusals >= _mostRefusals) {
      _reading = found;
    }
    return found;
  } finally {
    _finding = null;
  }
}

Future<ImageReading> _exactReading() async {
  const side = 128;
  final random = math.Random(1);
  final noise = Uint8List(side * side * 4);
  for (var i = 0; i < noise.length; i++) {
    noise[i] = i % 4 == 3 ? 255 : random.nextInt(256);
  }
  final image = await imageFromRgba(noise, side, side);
  try {
    if (_same(await ImageReading.drawn._read(image), noise)) {
      return ImageReading.drawn;
    }
    try {
      final read = await ImageReading.floats._read(image);
      if (_same(read, noise)) return ImageReading.floats;
      _refusals = read == null ? _refusals + 1 : _mostRefusals;
    } on Exception {
      _refusals++;
    }
    return ImageReading.direct;
  } finally {
    image.dispose();
  }
}

bool _same(ByteData? read, Uint8List pixels) =>
    read != null && listEquals(Uint8List.sublistView(read), pixels);

Future<ByteData?> _direct(ui.Image image) => image.toByteData();

Future<ByteData?> _drawn(ui.Image image) async {
  if (_drawnInTests case final read?) return read(image);
  final picture = _pictureOf(image);
  final ui.Image copy;
  try {
    copy = await picture.toImage(image.width, image.height);
  } finally {
    picture.dispose();
  }
  return _readAndDispose(copy);
}

Future<ByteData?> _inFloats(ui.Image image) async {
  if (_floatsInTests case final read?) return read(image);
  final picture = _pictureOf(image);
  final ui.Image copy;
  try {
    copy = picture.toImageSync(
      image.width,
      image.height,
      targetFormat: ui.TargetPixelFormat.rgbaFloat32,
    );
  } finally {
    picture.dispose();
  }
  return _readAndDispose(copy);
}

ui.Picture _pictureOf(ui.Image image) {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawImage(
    image,
    ui.Offset.zero,
    ui.Paint()
      ..blendMode = ui.BlendMode.src
      ..isAntiAlias = false,
  );
  return recorder.endRecording();
}

Future<ByteData?> _readAndDispose(ui.Image copy) async {
  try {
    return await copy.toByteData();
  } finally {
    copy.dispose();
  }
}

/// Null: only a browser has an image's pixels at hand.
ByteData? imagePixelsNow(ui.Image image) => null;

/// Runs [work] off the UI thread where the platform can.
Future<T> runAside<T>(FutureOr<T> Function() work) => Isolate.run(work);

/// Whether [pack] copies, so that the list may be written to again.
const bool packCopies = true;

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

/// As [ownFloats], for bytes.
Uint8List ownBytes(Uint8List list) => list;

class Worker {
  Worker._(this._isolate, this._inbox, this._died);

  final Isolate _isolate;
  final ReceivePort _inbox;
  final ReceivePort? _died;
  late final SendPort _port;

  /// Only a browser's page can start workers before the map does.
  bool get ahead => false;

  /// Only a browser's worker waits for the page's thread to start.
  bool get starting => false;

  void send(Object? message) => _port.send(message);

  void close() {
    _inbox.close();
    _died?.close();
    _isolate.kill(priority: Isolate.immediate);
  }
}

/// Only a browser needs a script to build tiles off its one thread.
const String? defaultWorkerScript = null;

/// The script a browser builds tiles and draws glyphs in; unused here.
String? workerScript;

/// Whether a worker sends the page plain pixels, for a browser only.
const bool plainRasters = true;

/// A raster of premultiplied [rgba] pixels made ready to go to the page.
Future<Object> rasterForPage(
  Uint8List rgba,
  int width,
  int height, {
  bool plain = false,
}) async => pack(rgba);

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
/// [onDied] is told when an error in it ends the isolate. [script] and
/// [beside] are for a browser only.
Future<Worker> startWorker(
  WorkerBody body,
  List<Object?> init,
  void Function(Object? message) onMessage, {
  void Function(Object error)? onDied,
  String? script,
  String? debugName,
  Worker? beside,
}) async {
  final inbox = ReceivePort();
  final died = onDied == null ? null : ReceivePort();
  final Isolate isolate;
  try {
    isolate = await Isolate.spawn(
      _run,
      [inbox.sendPort, body, init, Isolate.current],
      onError: died?.sendPort,
      onExit: died?.sendPort,
      debugName: debugName,
    );
  } catch (_) {
    inbox.close();
    died?.close();
    rethrow;
  }
  final ready = Completer<SendPort>();
  final worker = Worker._(isolate, inbox, died);
  inbox.listen((message) {
    if (message is SendPort) {
      ready.complete(message);
    } else {
      onMessage(message);
    }
  });
  died?.listen((message) {
    worker.close();
    final why = message is List ? message.first : 'it ended';
    final error = StateError('${debugName ?? 'A worker'} died: $why');
    ready.isCompleted ? onDied!(error) : ready.completeError(error);
  });
  worker._port = await ready.future;
  return worker;
}

Future<void> _run(List<Object?> args) async {
  final out = args[0]! as SendPort;
  final inbox = ReceivePort();
  // An app left and opened again starts Flutter anew in the same process. The
  // old one ends without a word, and a worker that lives on keeps its whole
  // heap, with all the map held on the GPU.
  final left = RawReceivePort(Isolate.exit);
  (args[3]! as Isolate).addOnExitListener(left.sendPort);
  out.send(inbox.sendPort);
  await (args[1]! as WorkerBody)(args[2]! as List<Object?>, out.send, inbox);
}
