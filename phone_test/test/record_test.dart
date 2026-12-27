import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:phone_test/measure.dart';
import 'package:phone_test/record.dart';

void main() {
  test('frames are told by median, 99th percentile, slowest and late', () {
    final frames = Frames();
    for (var i = 1; i <= 100; i++) {
      frames.add(i * 100, 1000, 9950);
    }
    expect('$frames', 'ui 5.0/9.9/10.0, raster 1.0/1.0/1.0, 1.0% of 100 late');
    expect('${Frames()}', 'no frames');
  });

  test('a run goes on where the app ended', () {
    final folder = Directory.systemTemp.createTempSync('phone_test');
    addTearDown(() => folder.deleteSync(recursive: true));
    Record.open(folder.path)
      ..started = true
      ..step = 2
      ..facts.add('A phone')
      ..answers[0] = Answer('One', verdict: 'fine', measured: '3 frames')
      ..answers[1] = Answer('Two', verdict: 'WRONG', note: 'it blinks')
      ..fault('Dart: broken\nat a line')
      ..fault('Dart: broken\nat another');
    final again = Record.open(folder.path);
    expect(again.step, 2);
    expect(again.started, isTrue);
    expect(
      again.text(),
      'vmap phone test: 1 fine, 1 wrong, 0 skipped\n'
      'A phone\n'
      'Frames: median/p99/slowest in ms. Late: longer than the screen waits. '
      'Empty patches and GPU behind: in how many frames.\n'
      '\n'
      '1 One: fine\n'
      '   3 frames\n'
      '2 Two: WRONG - it blinks\n'
      '\n'
      'Faults told:\n'
      '2 x Dart: broken',
    );
  });

  test('a damaged file starts afresh', () {
    final folder = Directory.systemTemp.createTempSync('phone_test');
    addTearDown(() => folder.deleteSync(recursive: true));
    File('${folder.path}/run.json').writeAsStringSync('{"step": 4');
    expect(Record.open(folder.path).step, 0);
  });
}
