import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/style/expr.dart';
import 'package:vmap/src/style/transitions.dart';

Map<String, Object?> _style(num width) => {
  'layers': [
    {
      'id': 'road',
      'type': 'line',
      'paint': {'line-width': width},
    },
  ],
};

double _widthAt(Map<String, Object?> document, double ms) {
  final layer = (document['layers']! as List).single as Map;
  final width = compileExpr((layer['paint'] as Map)['line-width']);
  return asNumber(width(EvalContext()..nowMs = ms))!.toDouble();
}

void main() {
  test('a change made during another goes on from what was drawn', () {
    final all = PaintTransitions()..apply(_style(0), 0);
    final wider = all.apply(_style(10), 1000);
    expect(_widthAt(wider, 1000), 0);
    expect(_widthAt(wider, 1150), closeTo(5, 1e-9));
    final back = all.apply(_style(0), 1150);
    expect(_widthAt(back, 1150), closeTo(5, 1e-9));
    expect(_widthAt(back, 1450), 0);
  });

  test('a slider dragged for long keeps few changes and ends on its last', () {
    final all = PaintTransitions()..apply(_style(0), 0);
    late Map<String, Object?> document;
    var last = 0.0;
    for (var i = 1; i <= 200; i++) {
      final now = 1000 + i * 16.0;
      document = all.apply(_style(i), now);
      final width = _widthAt(document, now);
      expect(width, greaterThanOrEqualTo(last - 1e-9));
      last = width;
    }
    expect('$document'.length, lessThan(600));
    expect(_widthAt(document, 1000 + 200 * 16 + 300), 200);
  });
}
