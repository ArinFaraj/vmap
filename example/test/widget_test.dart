import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/vmap.dart';
import 'package:vmap_example/main.dart';

void main() {
  for (final name in samples.keys) {
    testWidgets('the sample "$name" shows a map', (tester) async {
      await tester.pumpWidget(const ExampleApp());
      await tester.scrollUntilVisible(find.text(name), 100);
      await tester.ensureVisible(find.text(name));
      await tester.pump();
      await tester.tap(find.text(name));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(Vmap), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
