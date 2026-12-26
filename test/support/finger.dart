import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';

/// Plays pointer events with their own times into the frames of a test.
class Fingers {
  Fingers(this.tester);

  final WidgetTester tester;
  final Map<int, TestPointer> _pointers = {};
  Duration now = const Duration(seconds: 1);

  Future<void> down(
    int finger,
    Offset at, {
    PointerDeviceKind kind = PointerDeviceKind.touch,
  }) => tester.sendEventToBinding(
    (_pointers[finger] = TestPointer(finger, kind)).down(at, timeStamp: now),
  );

  Future<void> move(int finger, Offset to) =>
      tester.sendEventToBinding(_pointers[finger]!.move(to, timeStamp: now));

  Future<void> up(int finger) =>
      tester.sendEventToBinding(_pointers[finger]!.up(timeStamp: now));

  Future<void> cancel(int finger) =>
      tester.sendEventToBinding(_pointers[finger]!.cancel(timeStamp: now));

  Future<void> frame([int milliseconds = 16]) async {
    final gone = Duration(milliseconds: milliseconds);
    now += gone;
    await tester.pump(gone);
  }

  /// A finger that comes down at [from], moves [speed] pixels a second for
  /// [frames] frames and lets go.
  Future<void> fling(Offset from, Offset speed, {int frames = 6}) async {
    await down(1, from);
    for (var i = 1; i <= frames; i++) {
      await frame(8);
      await move(1, from + speed * (i * 0.008));
    }
    await up(1);
  }
}
