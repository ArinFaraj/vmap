import 'package:material_ui/material_ui.dart';
import 'package:vmap/vmap.dart';

const _erbil = LatLng(36.1912, 44.0092);
const _oldTown = VmapBounds(LatLng(36.186, 44.003), LatLng(36.196, 44.016));
const _region = VmapBounds(LatLng(34.8, 42.4), LatLng(37.4, 46.4));

/// Moving the map from code within limits, and hearing who moves it.
class CameraSample extends StatefulWidget {
  const CameraSample({super.key});

  @override
  State<CameraSample> createState() => _CameraSampleState();
}

class _CameraSampleState extends State<CameraSample> {
  final _controller = VmapController()..fitBounds(_oldTown);
  String _last = 'Not moved yet';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _fly() async {
    final arrived = await _controller.flyTo(
      const VmapCamera(center: _erbil, zoom: 16.5, pitch: 60, bearing: -30),
    );
    if (mounted) setState(() => _last = arrived ? 'Arrived' : 'Interrupted');
  }

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Vmap(
        controller: _controller,
        limits: const VmapLimits(minZoom: 6, bounds: _region),
        onCameraMoveStarted: (reason) => setState(
          () => _last = switch (reason) {
            VmapMoveReason.gesture => 'You are moving it',
            VmapMoveReason.code => 'The app is moving it',
          },
        ),
      ),
      Align(
        alignment: Alignment.topCenter,
        child: Card(
          child: Padding(padding: const EdgeInsets.all(8), child: Text(_last)),
        ),
      ),
      Align(
        alignment: Alignment.bottomCenter,
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 8,
            children: [
              FilledButton(onPressed: _fly, child: const Text('Fly in')),
              FilledButton(
                onPressed: () => _controller.fitBounds(
                  _oldTown,
                  padding: const EdgeInsets.all(40),
                ),
                child: const Text('Old town'),
              ),
            ],
          ),
        ),
      ),
    ],
  );
}
