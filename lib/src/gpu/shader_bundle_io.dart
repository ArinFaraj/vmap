import 'dart:io';

import 'shader_bundle_cut.dart';

/// The file with the shaders this platform draws with.
final platformBundle = Platform.isIOS || Platform.isMacOS
    ? metalBundle
    : vulkanBundle;
