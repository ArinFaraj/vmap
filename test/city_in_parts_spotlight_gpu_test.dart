@Tags(['gpu'])
library;

import 'package:flutter_test/flutter_test.dart';

import 'support/city_in_parts.dart';

void main() {
  compareInParts(
    'buildings under a spotlight look the same where one pass may not hold '
    'them all',
    const [
      ('mercator', 1.0, 340.0, false, 'spot'),
      ('mercator', 0.6, 100.0, false, 'spot'),
      ('mercator', 1.0, 160.0, false, 'spot things'),
    ],
  );
}
