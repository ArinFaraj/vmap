import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// Calls back in the browser's next frame.
void Function(void Function(Duration now) run)? get askForFrame =>
    (run) => web.window.requestAnimationFrame(
      ((JSNumber ms) => run(
        Duration(microseconds: (ms.toDartDouble * 1000).round()),
      )).toJS,
    );
