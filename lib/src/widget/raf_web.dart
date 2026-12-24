import 'dart:js_interop';

import 'package:web/web.dart' as web;

void nextFrame(void Function() work) =>
    web.window.requestAnimationFrame(((JSNumber _) => work()).toJS);
