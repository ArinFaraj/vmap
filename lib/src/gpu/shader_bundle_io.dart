import 'dart:io';

import 'shader_bundle_cut.dart';

/// The file with the shaders this platform draws with: `flutter test` draws
/// with Vulkan on a Mac too.
final platformBundle =
    (Platform.isIOS || Platform.isMacOS) &&
        !Platform.environment.containsKey('FLUTTER_TEST')
    ? metalBundle
    : vulkanBundle;
