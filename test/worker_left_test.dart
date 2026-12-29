import 'dart:async';
import 'dart:isolate';

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/platform/io.dart';

void main() {
  test('a worker ends with the isolate that started it', () async {
    final beats = ReceivePort();
    var count = 0;
    final last = Stopwatch()..start();
    beats.listen((_) {
      count++;
      last.reset();
    });
    final ended = ReceivePort();
    await Isolate.spawn(_start, beats.sendPort, onExit: ended.sendPort);
    await ended.first;
    final since = Stopwatch()..start();
    while (last.elapsedMilliseconds < 500 && since.elapsed.inSeconds < 5) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    beats.close();
    expect(count, greaterThan(0));
    expect(since.elapsed.inSeconds, lessThan(5));
  });
}

Future<void> _start(SendPort beats) async {
  await startWorker(_beat, [beats], (_) {});
  await Future<void>.delayed(const Duration(milliseconds: 200));
  Isolate.exit();
}

Future<void> _beat(
  List<Object?> init,
  void Function(Object? message) send,
  Stream<Object?> inbox,
) async {
  Timer.periodic(
    const Duration(milliseconds: 20),
    (_) => (init[0]! as SendPort).send(null),
  );
}
