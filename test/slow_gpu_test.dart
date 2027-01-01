import 'dart:ui' show FrameTiming;

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/gpu/slow_gpu.dart';

void main() {
  void frames(SlowGpu slow, int windows, {required int lateEvery}) {
    for (var i = 0; i < windows * SlowGpu.window; i++) {
      slow.count(late: lateEvery > 0 && i % lateEvery == 0);
    }
  }

  test('a GPU late for every other frame is found slow, and stays so', () {
    final slow = SlowGpu();
    frames(slow, 1, lateEvery: 2);
    expect(slow.found, isFalse);
    frames(slow, 1, lateEvery: 2);
    expect(slow.found, isTrue);
    frames(slow, 5, lateEvery: 0);
    expect(slow.found, isTrue);
  });

  test('one that is late now and then is not', () {
    final slow = SlowGpu();
    frames(slow, 1, lateEvery: 1);
    frames(slow, 1, lateEvery: 0);
    frames(slow, 1, lateEvery: 1);
    frames(slow, 20, lateEvery: 5);
    expect(slow.found, isFalse);
  });

  group('by the time frames take', () {
    void weigh(
      SlowGpu slow,
      int windows, {
      required double perSecond,
      required double rasterMs,
      double rate = 60,
      int from = 0,
    }) {
      for (var i = 0; i <= windows * SlowGpu.window; i++) {
        slow.weigh(
          raster: (rasterMs * 1000).round(),
          finished: from + (i * 1e6 / perSecond).round(),
          turn: 1e6 / rate,
        );
      }
    }

    // What an Adreno 630 took for a city one step out: 52 frames a second with
    // the shadows, and all 60 without them.
    test('a GPU that Flutter waits for is found slow', () {
      final slow = SlowGpu();
      weigh(slow, 1, perSecond: 52, rasterMs: 15.5);
      expect(slow.found, isFalse);
      weigh(slow, 1, perSecond: 52, rasterMs: 15.5, from: 60000000);
      expect(slow.found, isTrue);
    });

    test('one that keeps up is not, however long it takes', () {
      final slow = SlowGpu();
      weigh(slow, 20, perSecond: 60, rasterMs: 15.5);
      weigh(slow, 20, perSecond: 60, rasterMs: 7.5, from: 60000000);
      expect(slow.found, isFalse);
    });

    test('two maps drawn in the same frames weigh them once', () {
      final frames = [
        for (var i = 1; i <= 240; i++)
          FrameTiming(
            vsyncStart: i * 19000 - 18000,
            buildStart: i * 19000 - 18000,
            buildFinish: i * 19000 - 16000,
            rasterStart: i * 19000 - 15500,
            rasterFinish: i * 19000,
            rasterFinishWallTime: i * 19000,
            frameNumber: i,
          ),
      ];
      final slow = SlowGpu();
      for (var at = 0; at < frames.length; at += 60) {
        for (var map = 0; map < 2; map++) {
          for (final frame in frames.skip(at).take(60)) {
            slow.time(frame, 60);
          }
        }
      }
      expect(slow.found, isTrue);
    });

    test('a display of 120 Hz gets as long as one of 60', () {
      final slow = SlowGpu();
      for (var i = 0; i < 250; i++) {
        slow.weigh(raster: 9000, finished: i * 10000, turn: 1e6 / 120);
      }
      expect(slow.found, isFalse);
    });

    test('an app that is late with its own work is no slow GPU', () {
      final slow = SlowGpu();
      weigh(slow, 20, perSecond: 40, rasterMs: 7.5);
      expect(slow.found, isFalse);
    });

    test('nor is a display that shows fewer than it says', () {
      final slow = SlowGpu();
      weigh(slow, 20, perSecond: 60, rasterMs: 7, rate: 120);
      expect(slow.found, isFalse);
    });

    test('a map that stood still between its frames is not weighed', () {
      final slow = SlowGpu();
      weigh(slow, 20, perSecond: 5, rasterMs: 190);
      expect(slow.found, isFalse);
    });
  });
}
