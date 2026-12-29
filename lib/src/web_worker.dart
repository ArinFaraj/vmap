/// The other half of [VmapEngine.useWebWorker]: what the worker script runs.
///
/// A browser gives Dart one thread, so without a worker tiles are built and
/// label glyphs drawn on the page's own. `tool/build_web_worker.dart` compiles this into the
/// `assets/vmap_worker.js` vmap ships. Only a web build can import this
/// library.
library;

import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'platform.dart' show WorkerBody;
import 'platform/web_codec.dart';
import 'raster/raster_dem.dart' show ShadeWorker, shadeWorkerMain;
import 'text/glyphs/glyph_worker.dart' show GlyphRasterWorker, glyphWorkerMain;
import 'tiles/ahead.dart';
import 'tiles/tile_worker.dart' show tileWorkerMain;

/// Builds tiles, draws label glyphs or shades heights for the page that
/// started this worker, as the first message it is sent asks.
void runVmapWorker() {
  final scope = globalContext as web.DedicatedWorkerGlobalScope;
  StreamController<Object?>? inbox;
  AheadTiles? ahead;
  void send(Object? answer) {
    final moved = <JSObject>[];
    scope.postMessage(encodeMessage(answer, moved), moved.toJS);
  }

  scope.onmessage = ((web.MessageEvent event) {
    if (event.data.isA<web.MessagePort>()) {
      return _runBeside(event.data! as web.MessagePort);
    }
    if (!event.data.isA<JSArray>()) {
      final told = event.data.dartify()! as Map;
      if (told case {'url': final String url, 'text': final String text}) {
        ahead?.tell(url, text);
      } else {
        ahead = AheadTiles(told, send);
      }
      return;
    }
    final message = decodeMessage(event.data);
    final open = inbox;
    if (open != null) return open.add(message);
    final box = inbox = StreamController<Object?>();
    scope.postMessage(null);
    final init = message! as List<Object?>;
    if (ahead case final ahead?) {
      unawaited(() async {
        if (await ahead.adopt(init)) return box.stream.forEach(ahead.ask);
        return tileWorkerMain(init, send, box.stream);
      }());
      return;
    }
    unawaited(_mainOf(init)(init, send, box.stream));
  }).toJS;
}

WorkerBody _mainOf(List<Object?> init) => switch (init.firstOrNull) {
  GlyphRasterWorker.glyphWorkerTag => glyphWorkerMain,
  ShadeWorker.tag => shadeWorkerMain,
  _ => tileWorkerMain,
};

/// Runs what the first message on [port] asks for beside what this worker
/// does already, until a null one ends it.
void _runBeside(web.MessagePort port) {
  StreamController<Object?>? inbox;
  void send(Object? answer) {
    final moved = <JSObject>[];
    port.postMessage(encodeMessage(answer, moved), moved.toJS);
  }

  port.onmessage = ((web.MessageEvent event) {
    final message = decodeMessage(event.data);
    if (message == null) {
      inbox?.close();
      port.close();
      return;
    }
    if (inbox case final open?) return open.add(message);
    final box = inbox = StreamController<Object?>();
    final init = message as List<Object?>;
    unawaited(_mainOf(init)(init, send, box.stream));
  }).toJS;
}
