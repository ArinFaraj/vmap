@Tags(['gpu'])
library;

import 'package:flutter_test/flutter_test.dart';

import 'support/city_in_parts.dart';

void main() {
  compareInParts(
    'so do they beside things of the app and other buildings',
    const [
      ('mercator', 0.6, 20.0, true, 'things'),
      ('mercator', 1.0, 160.0, true, 'things panes two'),
      ('vertical-perspective', 0.6, 250.0, true, 'things panes'),
      ('mercator', 1.0, 340.0, false, 'things panes'),
      ('mercator', 0.6, 100.0, false, 'things panes two'),
      ('mercator', 0.6, 100.0, false, 'things panes samples'),
      ('mercator', 0.6, 200.0, false, 'two'),
    ],
  );
}
