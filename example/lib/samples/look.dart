import 'package:material_ui/material_ui.dart';
import 'package:vmap/vmap.dart';

const _styles = {
  'Light': VmapStyle.light,
  'Dark': VmapStyle.dark,
  'Liberty': VmapStyle.url('https://tiles.openfreemap.org/styles/liberty'),
  'Liberty, blue water': VmapStyle.url(
    'https://tiles.openfreemap.org/styles/liberty',
    edits: [
      VmapStyleEdit.paint('water', 'fill-color', Color(0xFF2A6FDB)),
      VmapStyleEdit.visible('building', false),
    ],
  ),
};

const _languages = {
  'The language of the app': null,
  'Local names': <String>[],
  'English': ['en'],
  'Kurdish': ['ckb', 'ku'],
};

/// Another style, a style with changes of the app's own, and the language of
/// the names.
class LookSample extends StatefulWidget {
  const LookSample({super.key});

  @override
  State<LookSample> createState() => _LookSampleState();
}

class _LookSampleState extends State<LookSample> {
  String _style = 'Light';
  String _language = 'The language of the app';

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _choice(_styles.keys, _style, (v) => _style = v),
          _choice(_languages.keys, _language, (v) => _language = v),
        ],
      ),
      Expanded(
        child: Vmap(
          initialCamera: const VmapCamera(
            center: LatLng(36.1912, 44.0092),
            zoom: 13,
          ),
          style: _styles[_style]!.copyWith(languages: _languages[_language]),
        ),
      ),
    ],
  );

  Widget _choice(
    Iterable<String> names,
    String chosen,
    void Function(String) choose,
  ) => DropdownButton<String>(
    value: chosen,
    items: [
      for (final name in names)
        DropdownMenuItem(value: name, child: Text(name)),
    ],
    onChanged: (name) => setState(() => choose(name!)),
  );
}
