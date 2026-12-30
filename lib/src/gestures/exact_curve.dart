import 'package:flutter/animation.dart';

extension ExactCurve on Curve {
  /// What [transform] gives, but exact. Flutter's [Cubic] stops looking for
  /// [t] within a thousandth, 12 ms of a flight of 12 seconds: frames nearer
  /// to each other than that get the same place, and the next one jumps.
  double exact(double t) {
    final curve = this;
    if (curve is! Cubic || t <= 0 || t >= 1) return transform(t);
    var from = 0.0, to = 1.0;
    for (var i = 0; i < 40; i++) {
      final middle = (from + to) / 2;
      if (_cubic(curve.a, curve.c, middle) < t) {
        from = middle;
      } else {
        to = middle;
      }
    }
    return _cubic(curve.b, curve.d, (from + to) / 2);
  }
}

double _cubic(double a, double b, double m) =>
    3 * a * (1 - m) * (1 - m) * m + 3 * b * (1 - m) * m * m + m * m * m;
