# Testing

A page with a map runs in a widget test. The map draws with Flutter's canvas
there, needs no setup, and gets no answers from the network, so give the page
a style of its own. That means letting the test choose it:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vmap/vmap.dart';

const blank = VmapStyle.json({
  'version': 8,
  'sources': <String, Object?>{},
  'layers': <Object?>[],
});

class CafePage extends StatefulWidget {
  const CafePage({this.style = VmapStyle.light, super.key});

  final VmapStyle style;

  @override
  State<CafePage> createState() => _CafePageState();
}

class _CafePageState extends State<CafePage> {
  String _text = 'Nothing picked';

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(_text)),
    body: Vmap(
      style: widget.style,
      initialCamera: const VmapCamera(center: LatLng(36.19, 44.01), zoom: 14),
      onTap: (_) => setState(() => _text = 'The map'),
      markers: [
        VmapMarker(
          point: const LatLng(36.19, 44.01),
          onTap: () => setState(() => _text = 'The cafe'),
          child: const Icon(Icons.location_on),
        ),
      ],
    ),
  );
}

void main() {
  testWidgets('a tap on the pin picks the cafe', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: CafePage(style: blank)));

    await tester.tap(find.byIcon(Icons.location_on));
    await tester.pumpAndSettle();
    expect(find.text('The cafe'), findsOneWidget);

    await tester.tapAt(const Offset(40, 300));
    await tester.pumpAndSettle();
    expect(find.text('The map'), findsOneWidget);
  });
}
```

- Give the page's `VmapController` to the test, and it can move the map and
  read `controller.camera`.
- The map waits after a tap, in case it is the first of two, so pump after one:
  `pumpAndSettle` does.
- Points, lines and areas of your own are drawn and tapped through isolates,
  which a widget test does not wait for by itself. Test what their `onTap` does
  by calling it, or run the page in an
  [integration test](https://docs.flutter.dev/testing/integration-tests).
