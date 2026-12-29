import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/widgets.dart';

import '../engine.dart';
import '../text/bidi.dart' show textIsRightToLeft;

/// The credit the style's sources ask for, small in the bottom right, or
/// the bottom left where text runs right to left, light or dark as the map
/// is. `Vmap` shows it by itself; another map widget that draws with
/// [engine] puts it over the map.
class VmapCredit extends StatefulWidget {
  const VmapCredit(this.engine, {super.key});

  final VmapEngine engine;

  @override
  State<VmapCredit> createState() => _VmapCreditState();
}

class _VmapCreditState extends State<VmapCredit> {
  static final _tags = RegExp('<[^>]*>');

  /// What it says now. The engine tells its listeners of every frame, and a
  /// build for each would have Flutter draw the app's canvases again.
  late final ValueNotifier<({String text, bool night})> _now = ValueNotifier(
    _read(),
  );

  /// The credits [_text] was made from.
  List<String> _credits = const [];
  String _text = '';

  ({String text, bool night}) _read() {
    final engine = widget.engine;
    final credits = engine.attributions;
    if (!listEquals(credits, _credits)) {
      _credits = credits;
      _text = {
        for (final a in credits)
          a.replaceAll(_tags, '').replaceAll('&copy;', '©').trim(),
      }.where((a) => a.isNotEmpty).join(' ');
    }
    return (text: _text, night: engine.darkBackground);
  }

  void _changed() => _now.value = _read();

  @override
  void initState() {
    super.initState();
    widget.engine.addListener(_changed);
  }

  @override
  void didUpdateWidget(VmapCredit old) {
    super.didUpdateWidget(old);
    if (old.engine == widget.engine) return;
    old.engine.removeListener(_changed);
    widget.engine.addListener(_changed);
    _changed();
  }

  @override
  void dispose() {
    widget.engine.removeListener(_changed);
    _now.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: _now,
    builder: (context, now, _) {
      final (:text, :night) = now;
      if (text.isEmpty) return const SizedBox.shrink();
      return SafeArea(
        child: Align(
          alignment: AlignmentDirectional.bottomEnd,
          child: Container(
            margin: const EdgeInsets.all(4),
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
            decoration: BoxDecoration(
              color: night ? const Color(0x99101828) : const Color(0xB3FFFFFF),
              borderRadius: BorderRadius.circular(3),
            ),
            child: Semantics(
              container: true,
              child: Text(
                text,
                textDirection: textIsRightToLeft(text)
                    ? TextDirection.rtl
                    : TextDirection.ltr,
                textScaler: MediaQuery.maybeTextScalerOf(context)
                    ?.clamp(maxScaleFactor: 1.6),
                style: TextStyle(
                  inherit: false,
                  fontSize: 10,
                  height: 1.2,
                  color: Color(night ? 0xFFC3CADB : 0xFF333333),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}
