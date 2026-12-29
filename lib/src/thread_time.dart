import 'dart:ffi';
import 'dart:io' show Platform;

/// The time this thread has run, in microseconds, without what it waited or
/// other threads had the core, or 0 where that is not known.
int threadMicros() {
  final read = _read;
  if (read == null || read(_id, _time) != 0) return 0;
  return _time[0] * 1000000 + _time[1] ~/ 1000;
}

final int _id = Platform.isMacOS || Platform.isIOS ? 16 : 3;

final Pointer<Int64> _time = DynamicLibrary.process()
    .lookupFunction<
      Pointer<Int64> Function(Size),
      Pointer<Int64> Function(int)
    >('malloc')(16);

final int Function(int, Pointer<Int64>)? _read = () {
  if (Platform.isWindows || sizeOf<IntPtr>() != 8) return null;
  try {
    return DynamicLibrary.process().lookupFunction<
      Int32 Function(Int32, Pointer<Int64>),
      int Function(int, Pointer<Int64>)
    >('clock_gettime', isLeaf: true);
  } catch (_) {
    return null;
  }
}();
