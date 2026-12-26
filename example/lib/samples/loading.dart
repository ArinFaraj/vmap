import 'package:material_ui/material_ui.dart';
import 'package:vmap/vmap.dart';

/// A cover while the map loads that says what is wrong and asks again. The
/// first address has no style.
class LoadingSample extends StatefulWidget {
  const LoadingSample({super.key});

  @override
  State<LoadingSample> createState() => _LoadingSampleState();
}

class _LoadingSampleState extends State<LoadingSample> {
  String _style = 'no-such-style';

  @override
  Widget build(BuildContext context) => Vmap(
    initialCamera: const VmapCamera(center: LatLng(36.19, 44.01), zoom: 12),
    style: VmapStyle.url('https://tiles.openfreemap.org/styles/$_style'),
    statusBuilder: (context, status) => ColoredBox(
      color: Theme.of(context).colorScheme.surface,
      child: Center(
        child: status.error == null
            ? const CircularProgressIndicator()
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('The map did not load'),
                  TextButton(
                    onPressed: () => setState(() => _style = 'liberty'),
                    child: const Text('Take a style that exists'),
                  ),
                ],
              ),
      ),
    ),
    onError: (error) => debugPrint('${error.kind} ${error.url}'),
  );
}
