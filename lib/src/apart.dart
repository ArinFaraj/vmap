/// Keeps a function out of the functions that call it in WebAssembly.
///
/// A browser compiles a hot function again to run faster, whole, while the
/// first tiles are being built. A long one that everything is folded into
/// takes a processor a tenth of a second, though only a few lines of it are
/// hot; cut up, only those are compiled again.
const apart = pragma('wasm:never-inline');
