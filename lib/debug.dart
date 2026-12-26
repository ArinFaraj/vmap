/// What the engine counts and times, for benchmarks and diagnosis:
/// `VmapEngine.stats` is a [VmapStats], and `VmapEngine.clock` what times its
/// fades and placements.
library;

export 'src/engine.dart' show VmapEngineClock;
export 'src/stats.dart' show VmapLabelWork, VmapStats, VmapTimings;
