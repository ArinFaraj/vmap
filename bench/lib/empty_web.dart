import 'dart:js_interop';

import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

/// A Flutter page with nothing on it, which posts what compare_web.dart
/// posts, so tool/style_compare/web_load.mjs can time Flutter's own start.
Future<void> main() async {
  final started = web.window.performance.now();
  void mark(String what, double at) => web.window.parent?.postMessage(
    {'type': what, 'at': at}.jsify(),
    '*'.toJS,
  );
  runApp(const ColoredBox(color: Color(0xFFFFFFFF)));
  mark('style', started);
  await WidgetsBinding.instance.endOfFrame;
  mark('idle', web.window.performance.now());
}
