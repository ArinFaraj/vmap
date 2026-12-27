# Where the map runs, and on what

What each platform draws the map with, checked against Flutter's own docs and
engine source in November 2026 (Flutter 3.50.1, and master on the same day).
Recheck when Flutter moves on: Flutter GPU is still a preview that every
platform leaves off unless asked, and the Android rules below have changed
twice since 3.22.

## The short version

The GPU renderer (Flutter GPU, through the WebGL2 shim on the web) runs on
every platform Flutter ships for. The canvas renderer is only needed for
Android 9 and older, Android devices with a Vivante GPU, browsers without
WebGL2, and Flutter's test runner.

| Platform | Flutter's renderer | Flutter GPU | The map draws with | Run so far |
|---|---|---|---|---|
| iOS | Impeller, the only one | yes, `FLTEnableFlutterGPU` in `Info.plist` | GPU | an iPhone 13 Pro on iOS 27.2 (flat, 3D, Liberty and Dark, 120 frames a second), the simulator |
| Android 10+ with Vulkan 1.1 | Impeller on Vulkan | yes, `io.flutter.embedding.android.EnableFlutterGPU` in vmap's own manifest, which Android merges into the app's | GPU | two phones (a vivo V2514 on 3.50, flat, 3D and terrain), the emulator |
| Android 10+ without usable Vulkan | Impeller on OpenGL ES | yes, the same flag | GPU, on OpenGL ES | a OnePlus 8 Pro, flat and 3D; the emulator, flat and 3D with terrain |
| Android 9 and older | Skia on OpenGL ES, unless forced (below) | no, unless forced | canvas | not yet |
| Android with a Vivante GPU | Skia on OpenGL ES, unless forced | no, unless forced | canvas | not yet |
| macOS | Impeller, default since 3.47 | yes, `FLTEnableFlutterGPU` in `Info.plist` | GPU | yes, most development |
| Windows | Impeller, default since 3.47 | yes from 3.47.1: `project.set_enable_flutter_gpu(true)` on the `DartProject` | GPU | in CI, on a machine without a GPU |
| Linux | Impeller, default since 3.47 | yes from 3.47.1: `fl_dart_project_set_enable_flutter_gpu(project, TRUE)` | GPU | in CI, on a machine without a GPU |
| Web | Skia (CanvasKit) | not built in; the WebGL2 shim from flutter_scene stands in | GPU, through WebGL2 | Chrome, Safari; Firefox 162 and WebKitGTK 2.52 with `tool/browsers.sh` |
| `flutter test` | the tester | not checked | canvas | yes, every unit and golden test |

On Android vmap is a plugin only for its manifest: the build merges it into
the app's, which gives the app the switch and the internet permission. A
plugin cannot change an app's `Info.plist` or runner code, so iOS, macOS,
Windows and Linux apps set their switch themselves. During development
`flutter run --enable-flutter-gpu` switches Flutter GPU on for one run on any
platform.

## Android in detail

From `flutter_main.cc` and `android_context_dynamic_impeller.cc` on Flutter's
`main` branch:

1. With Impeller on, Android 10 (API 29) or newer, and no Vivante GPU, the
   engine auto-selects: it tries a Vulkan context and uses Impeller's OpenGL ES
   backend when Vulkan is missing, older than 1.1, lacks the extensions it
   needs, or is a known bad driver. Known bad drivers include emulators,
   Huawei devices, and MediaTek parts below vendor API 32 (the log says "Known
   bad Vulkan driver encountered, falling back to OpenGLES."). Both backends
   are Impeller, so Flutter GPU and 3D work on either.
2. Below Android 10, or on a Vivante GPU, the engine uses Skia on OpenGL ES.
   There is no Impeller there, so no Flutter GPU, and the map falls back to
   the canvas.
3. An app can force Impeller's OpenGL ES backend on every device with
   `<meta-data android:name="io.flutter.embedding.android.ImpellerBackend"
   android:value="opengles" />`. That brings Flutter GPU to Android 9 and
   older and to Vivante devices, but it also moves Vulkan devices to OpenGL
   ES. There is no setting for "Vulkan where possible, Impeller OpenGL ES
   elsewhere" below Android 10.

The engine's own `impeller/docs/android.md` still says the fallback is Skia
"during the preview period"; the source above is newer than that note.

## What each backend asks of the renderer

Found on real phones with Flutter 3.50, in November 2026. Neither shows on
a Mac, in a browser or in the emulator.

- **Vulkan: one pass a texture a frame, always the same shape.** Since
  [flutter/flutter#187470](https://github.com/flutter/flutter/pull/187470),
  merged in June 2026, Impeller's Vulkan backend keeps the first render
  pass and framebuffer made for a texture and begins every later pass on
  it as that one. A second pass that asks to keep the texture's contents
  clears them, and a different depth attachment is ignored. Up to 0.29.3
  the map's text went into a second pass on the frame, which left a Vulkan
  phone with labels over an empty map. Whatever is drawn over a frame goes
  into the pass still open on it, and that pass's commands are sent last.
  `flutter test --enable-impeller` runs on Vulkan on a Mac, so
  `test/frame_passes_gpu_test.dart` holds this. The terrain atlas is the
  one texture drawn with a keep-contents pass every time, its first
  included; it draws right on both phones, though the contents of its
  first pass are undefined.
- **OpenGL ES: a one-channel texture is alpha.** A red one
  (`r8UNormInt`) draws nothing on an Adreno 650. An alpha one
  (`a8UNormInt`) reads its value in alpha on Metal, Vulkan and OpenGL ES.
  The web shim has red only, so the glyph atlas's shader is told which
  channel to read.

- **Flutter 3.52 beta: passes are encoded later.** Flutter GPU there records
  a frame's passes and encodes them on the raster thread, so a
  `Picture.toImage` right after a submit can miss them. The GPU tests wait
  for the submit's completion before they read a picture. The Linux app and
  the web draw the same map on 3.47.1, 3.50.4 and 3.52.0-0.2.pre.

- **OpenGL ES: 256 uniform vectors for a vertex shader.** The standard asks no
  more of a driver, and one that offers just that refuses a shader that
  declares more, after which the map falls back to the canvas. The Android
  emulator in CI is such a driver.

## What has not been tried

- Forcing `ImpellerBackend=opengles` on a phone that would pick Vulkan
  (see the roadmap). OpenGL ES 2.0 hardware may lack what the renderer
  leans on: depth and stencil formats, multisampling.
- Windows and Linux on a real GPU. CI draws a small map there in software.
- Firefox on a real GPU, an iPhone's Safari, a trackpad and fingers in either,
  and Edge. `tool/browsers.sh` compares Firefox 162 and WebKitGTK 2.52 with
  Chrome on a software GPU; WebKitGTK is not Safari.
- Safari 27.2 by a script. On GitHub's hosted Macs it shows no canvas at all,
  not even a plain one, and loses every picture made in a worker, so only its
  errors and gestures could be read there.
- Whether `flutter test` can run Flutter GPU. Until it can, map screens in
  widget and golden tests draw through the canvas renderer.

## Sources

- [Flutter docs: Impeller rendering engine](https://docs.flutter.dev/perf/impeller),
  updated 2026-08-21 for Flutter 3.47.
- [Flutter-GPU.md](https://github.com/flutter/flutter/blob/main/docs/engine/impeller/Flutter-GPU.md):
  Flutter GPU "requires Impeller" and "is in an early preview state and does
  not guarantee API stability".
- [impeller/docs/android.md](https://github.com/flutter/flutter/blob/main/docs/engine/impeller/docs/android.md).
- [flutter_main.cc](https://github.com/flutter/flutter/blob/main/engine/src/flutter/shell/platform/android/flutter_main.cc),
  [android_context_dynamic_impeller.cc](https://github.com/flutter/flutter/blob/main/engine/src/flutter/shell/platform/android/android_context_dynamic_impeller.cc),
  [FlutterEngineFlags.java](https://github.com/flutter/flutter/blob/main/engine/src/flutter/shell/platform/android/io/flutter/embedding/engine/flags/FlutterEngineFlags.java).
- [flutter_scene on pub.dev](https://pub.dev/packages/flutter_scene): platform
  table, Windows and Linux from Flutter 3.47.1, and the per-platform switches.
