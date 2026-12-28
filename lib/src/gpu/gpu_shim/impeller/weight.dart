part of '_gpu.dart';

/// Tells Dart how much GPU memory a texture or a buffer holds. Flutter GPU
/// frees it with its Dart object and does not say how much that is, so Dart
/// sees a few bytes and may leave hundreds of megabytes uncollected.
final class _Weight implements ffi.Finalizable {}

final Expando<_Weight> _weights = Expando();

/// Freeing no address does nothing: only the size it is told matters.
final ffi.NativeFinalizer? _scale = () {
  try {
    return ffi.NativeFinalizer(
      ffi.DynamicLibrary.process().lookup<ffi.NativeFinalizerFunction>('free'),
    );
  } catch (_) {
    return null;
  }
}();

/// The bytes of the textures and buffers Dart has not collected yet, and of
/// those that live within a pass, which take nothing on a phone.
int gpuHeld = 0, gpuHeldInPasses = 0;

final Finalizer<(int, bool)> _gone = Finalizer(_count);

void _count((int, bool) of) {
  if (of.$2) {
    gpuHeldInPasses += of.$1;
  } else {
    gpuHeld += of.$1;
  }
}

DeviceBuffer weighBuffer(DeviceBuffer buffer) =>
    _weigh(buffer, buffer.sizeInBytes);

Texture weighTexture(Texture texture) => _weigh(
  texture,
  texture.getBaseMipLevelSizeInBytes() * texture.sampleCount,
  inPasses: texture.storageMode == StorageMode.deviceTransient,
);

T _weigh<T extends Object>(T made, int bytes, {bool inPasses = false}) {
  final weight = _weights[made] = _Weight();
  _scale?.attach(weight, ffi.nullptr, externalSize: bytes);
  _count((bytes, inPasses));
  _gone.attach(made, (-bytes, inPasses));
  return made;
}

/// Has Dart collect what is no longer referenced, until [gone] is. An app at
/// rest allocates nothing, so it would never do so, and what a closed map held
/// on the GPU would stay. Garbage in small steps lets it mark beside the app
/// instead of stopping it.
void collectSoon(Object gone) => _collect(WeakReference(gone));

// Apart from the caller, whose variables a closure would keep alive.
void _collect(WeakReference<Object> gone) => Zone.root.run(() {
  var steps = 0;
  Timer.periodic(const Duration(milliseconds: 50), (timer) {
    if (gone.target == null || steps++ == 64) return timer.cancel();
    Uint8List(4 << 20);
  });
});
