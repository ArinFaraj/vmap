import 'package:flutter/widgets.dart';

import '../engine.dart';

/// The credit the style's sources ask for, small in the bottom right, light
/// or dark as the map is. `Vmap` shows it by itself; another map widget that
/// draws with [engine] puts it over the map.
class VmapCredit extends StatelessWidget {
  const VmapCredit(this.engine, {super.key});

  final VmapEngine engine;

  static final _tags = RegExp('<[^>]*>');

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: engine,
    builder: (context, _) {
      final text = {
        for (final a in engine.attributions)
          a.replaceAll(_tags, '').replaceAll('&copy;', '©').trim(),
      }.where((a) => a.isNotEmpty).join(' ');
      if (text.isEmpty) return const SizedBox.shrink();
      final night = (engine.backgroundColor?.computeLuminance() ?? 1) < 0.2;
      return SafeArea(
        child: Align(
          alignment: Alignment.bottomRight,
          child: Container(
            margin: const EdgeInsets.all(4),
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
            decoration: BoxDecoration(
              color: night ? const Color(0x99101828) : const Color(0xB3FFFFFF),
              borderRadius: BorderRadius.circular(3),
            ),
            child: Text(
              text,
              style: TextStyle(
                inherit: false,
                fontSize: 10,
                height: 1.2,
                color: Color(night ? 0xFFC3CADB : 0xFF333333),
              ),
            ),
          ),
        ),
      );
    },
  );
}
