import 'dart:async';
import 'dart:collection';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

final Queue<Completer<void>> _waiting = Queue();
final web.MessagePort _bell = () {
  final channel = web.MessageChannel();
  channel.port1.onmessage = ((web.MessageEvent _) {
    _waiting.removeFirst().complete();
  }).toJS;
  return channel.port2;
}();

/// Completes once the messages that have arrived are taken in. A browser
/// holds a timer set by a timer back for 4 ms, and a message not at all.
Future<void> nextTurn() {
  final turn = Completer<void>();
  _waiting.add(turn);
  _bell.postMessage(null);
  return turn.future;
}
