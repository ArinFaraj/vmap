import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/widget/motion_ticker.dart';

void main() {
  testWidgets('ticks from zero in Flutter\'s frames until stopped', (
    tester,
  ) async {
    final told = <int>[];
    late final MotionTicker ticker;
    ticker = MotionTicker(tester, (elapsed) {
      told.add(elapsed.inMilliseconds);
      if (told.length == 3) ticker.stop();
    });
    ticker.start(null);
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 10));
    }
    expect(told, [0, 10, 20]);
    ticker.start(null);
    await tester.pump(const Duration(milliseconds: 10));
    expect(told.last, 0);
    ticker.dispose();
    expect(SchedulerBinding.instance.transientCallbackCount, 0);
  });
}
