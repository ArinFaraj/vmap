import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/labels/label_rules.dart';

void main() {
  final slant = math.cos(70 * math.pi / 180);
  double ratio(double depth) => 0.5 + 0.5 / depth;

  test('street names too flat to read are left out near the horizon', () {
    const rules = LabelRules.vmap;
    expect(rules.lostToTilt(13, ratio(1), slant, shown: false), isFalse);
    expect(rules.lostToTilt(13, ratio(4), slant, shown: false), isTrue);
  });

  test('a street name that shows is left out a little later', () {
    const rules = LabelRules.vmap;
    expect(rules.lostToTilt(13, ratio(1.5), slant, shown: false), isTrue);
    expect(rules.lostToTilt(13, ratio(1.5), slant, shown: true), isFalse);
  });

  test('a style with its own glyphs keeps the names MapLibre keeps', () {
    const rules = LabelRules.mapLibre;
    expect(rules.lostToTilt(13, ratio(4), slant, shown: false), isFalse);
  });
}
