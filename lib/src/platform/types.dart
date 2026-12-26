import 'dart:async';
import 'dart:typed_data';

/// What a server answered.
class Reply {
  const Reply(this.status, this.bytes);

  final int status;
  final Uint8List bytes;

  /// The body of a 200 answer to [url]. Any other answer throws
  /// [HttpFailure].
  Uint8List okBody(String url) =>
      status == 200 ? bytes : throw HttpFailure(status, url);
}

/// A server answered with something other than what was asked for.
class HttpFailure implements Exception {
  const HttpFailure(this.status, this.url);

  final int status;
  final String url;

  /// Whether the server lacks what was asked for, or will not give it.
  bool get lacking => status == 403 || status == 404 || status == 410;

  /// Whether asking again may help.
  bool get passing => status >= 500 || status == 429 || status == 408;

  @override
  String toString() => 'HTTP $status for $url';
}

/// The code a worker runs: it reads what it is sent from [inbox] and answers
/// through [send].
typedef WorkerBody = Future<void> Function(
  List<Object?> init,
  void Function(Object? message) send,
  Stream<Object?> inbox,
);

/// Lets whoever asked for something call it off.
class Cancel {
  bool _cancelled = false;
  final List<void Function()> _listeners = [];

  bool get cancelled => _cancelled;

  void cancel() {
    if (_cancelled) return;
    _cancelled = true;
    for (final listener in _listeners) {
      listener();
    }
    _listeners.clear();
  }

  /// Calls [listener] once this is cancelled, at once if it is already.
  void onCancel(void Function() listener) {
    if (_cancelled) {
      listener();
    } else {
      _listeners.add(listener);
    }
  }
}

/// What was asked for was called off with a [Cancel].
class Cancelled implements Exception {
  const Cancelled();

  @override
  String toString() => 'Cancelled';
}
