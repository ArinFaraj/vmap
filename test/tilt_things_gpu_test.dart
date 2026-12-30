@Tags(['gpu'])
library;

import 'package:flutter_test/flutter_test.dart';

import 'support/tilt.dart';

void main() {
  tiltsAndBack(
    ' beside things of the app where twice is a lot',
    things: true,
    passBytes: 400000,
  );
  tiltsAndBack(
    ' beside things of the app where once is too much',
    things: true,
    passBytes: 100000,
  );
}
