/// What Flutter GPU was asked for, by name. tool/fixed_views.sh puts the
/// flutter_gpu that counts it in this file's place.
Map<String, int> get gpuCounts =>
    throw UnsupportedError('run with tool/fixed_views.sh');

/// The bytes of the textures and buffers held, by kind.
Map<String, int> gpuHeld() =>
    throw UnsupportedError('run with tool/fixed_views.sh');
