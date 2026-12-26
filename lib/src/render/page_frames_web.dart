import 'dart:js_interop';
import 'dart:ui' show VoidCallback;

import 'package:web/web.dart' as web;

/// Calls back in the browser's next frame.
void Function(VoidCallback run)? get askForFrame =>
    (run) => web.window.requestAnimationFrame(((JSNumber _) => run()).toJS);
