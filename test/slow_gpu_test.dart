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
}
