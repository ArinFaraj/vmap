@Tags(['gpu'])
library;

import 'package:flutter_test/flutter_test.dart';

import 'support/city_in_parts.dart';

void main() {
  compareInParts(
    'buildings look the same where one pass may not hold them all',
    const [
      ('mercator', 0.6, 20.0, true, ''),
      ('mercator', 1.0, 160.0, true, ''),
      ('vertical-perspective', 0.6, 250.0, true, ''),
      ('mercator', 1.0, 340.0, false, ''),
      ('mercator', 0.6, 100.0, false, ''),
    ],
  );
  compareInParts(
    'fog lies behind buildings under a layer on the ground',
    const [
      ('mercator', 1.0, 20.0, false, 'fog'),
      ('mercator', 0.6, 100.0, false, 'fog'),
    ],
  );
}
