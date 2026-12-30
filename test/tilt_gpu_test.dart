@Tags(['gpu'])
library;

import 'package:flutter_test/flutter_test.dart';

import 'support/tilt.dart';

void main() {
  tiltsAndBack('', things: false);
  tiltsAndBack(
    ' where twice is too much for a pass',
    things: false,
    passBytes: 400000,
  );
}
