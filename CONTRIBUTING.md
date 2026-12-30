# Contributing to vmap

Bug reports, fixes and new features are welcome. For a large change, open an
issue first so the approach can be agreed before the work starts.

## Setting up

vmap needs Flutter 3.47.1 or newer. CI tests it on that version and on the
latest stable release, and the Platforms workflow draws a map on every platform
each week, on stable and on beta.

```sh
git clone https://github.com/ArinFaraj/vmap.git
cd vmap
dart run tool/build_web_worker.dart
tool/check.sh
```

The web worker, `assets/vmap_worker.js`, is compiled from `lib` and is not
kept in git. The tests and every web build need it, so build it once after
cloning, and again when `test/web_worker_test.dart` says it is older than the
code. `tool/check.sh` builds it too.

## Commands

| To | Run |
| --- | --- |
| ready a Linux machine for all of the below | `tool/setup_linux.sh` |
| run what CI checks: formatting, the analyzer, every package's tests and the publish dry run | `tool/check.sh`, with `--gpu` on a Mac or Linux for the Flutter GPU tests too |
| run only what your changes can break, before a push | `tool/check.sh --changed` |
| compile and run the code in the guides and READMEs, and follow their links | `dart run tool/check_guides.dart` |
| check what `dart fix` makes of code written for old names, after a change to `lib/fix_data.yaml` | `dart run tool/check_fixes.dart`, with `--write` to take its result |
| make the flutter_map adapter's package as pub.dev takes it | `tool/adapter_package.sh` |
| run the unit and golden tests | `flutter test` |
| run the tests that draw with Flutter GPU, on a Mac or Linux | `tool/gpu_tests.sh`, or `tool/gpu_tests.sh moving` for those with "moving" in their name |
| run the map on Vulkan with its validation layers, on Linux | `tool/vulkan.sh` |
| save the built in style's pictures anew, after a change of its look | `flutter test --enable-impeller --enable-flutter-gpu --update-goldens test/own_style_gpu_test.dart` |
| draw a map with the example app on a device or desktop | `flutter test integration_test -d <device>`, in `example/`, after the web worker is built |
| build the web worker | `dart run tool/build_web_worker.dart` |
| run the example app | `flutter run`, in `example/` |
| run the demo | `flutter run -d chrome --wasm`, in `demo/` |
| run MapLibre's render tests against a checkout of maplibre-gl-js | `tool/render_suite.sh` |
| set vmap beside MapLibre GL JS over the same views and write doc/versus-maplibre.md | `tool/versus.sh` |
| draw the fixed views and count what a frame of each costs | `tool/fixed_views.sh` |
| play a tilt and a dive frame by frame in Chrome and fail when the picture jumps | `tool/steady.sh` |
| measure the table of target numbers, with that checkout | `tool/targets.sh` |
| check that every name in the MapLibre style spec is read or listed | `dart run tool/check_spec.dart` |
| measure what moving many points of an app's own costs | `tool/data_updates.sh` |
| try to break the map on Linux: cut flights, fingers, odd sizes, swapped styles, the background, damaged tiles, layers and languages of the app; and compare the picture afterwards | `tool/robust.sh` |
| do the same on an Android emulator or a phone | `tool/robust_android.sh <device>` |
| open every kind of scene in Firefox, WebKit and Safari and compare it with Chrome: pictures, gestures, taps, a lost WebGL context, the console | `tool/browsers.sh` |
| draw real styles next to MapLibre GL JS | `tool/compare_style.sh` |
| draw the pictures in the README | `tool/readme_shots.sh` |
| see the notes a release of version X.Y.Z will get | `tool/release_notes.sh X.Y.Z` |

## Pull requests

- Open them against `main`, one change each.
- A bug fix comes with a test that fails without it.
- `tool/check.sh` passes. A change to the GPU renderer also passes
  `tool/check.sh --gpu` on a Mac or Linux.
- The first line of a commit message says what changed in 72 characters or
  fewer. The body, when there is one, says why.
- Code comments explain what the code cannot say for itself, such as a
  platform quirk or a spec requirement. Most code needs none.
- A block of Dart in a guide or README compiles: one with imports as a whole
  file, any other as a piece that knows the names in `tool/guides/names.dart`.
- User facing changes get a line in `CHANGELOG.md` under the next version.
- Your commits stay yours: they are merged as they are, with a merge commit,
  never squashed or copied, and changes on top are commits of their own. Give
  them an email that your GitHub account knows, its noreply address included,
  or GitHub cannot list you as a contributor.

## What CI runs

A pull request waits for CI and MapLibre's render tests, all on Linux and dealt
out to many machines (`tool/part_of_tests.sh`): two to three minutes. What needs
a Mac, Windows, an Android emulator or the oldest Flutter, Vulkan's long
movements and the scenes in Chrome and Firefox are the Other platforms workflow,
which runs on main after a merge and before every release. A new test file needs
no entry anywhere; one that takes more than a few seconds gets a line in
`tool/test_seconds.tsv`, so that the machines stay even.

A commit runs what its files need (`tool/ci_scope.sh`): only the checks, the unit
tests and the demo's build when nothing but documents or the demo changed since a
run that passed in the last week, no job when the files are the same. On a branch
that is still worked on, `gh workflow run ci.yml --ref <branch> -f quick=true`
leaves out the package, the example and the demo. `-f fresh=true` takes nothing
from the cache, as a release does.

## Generated files

| File | Made by |
| --- | --- |
| `assets/vmap_worker.js` (not in git) | `dart run tool/build_web_worker.dart` |
| `lib/src/text/unicode_data.g.dart` | `dart run tool/gen_unicode.dart <ucd dir>` |
| `lib/src/data/layers.g.dart` | `dart run tool/gen_layers.dart`, after a new version of the style spec or a change to `tool/style_spec_gaps.tsv` |
| `test/fixtures/shaping.json` | `dart run tool/gen_shaping_fixtures.dart` |
| `lib/src/gpu/gpu_shim/web/shader_bundle_generated.dart` | `tool/gen_shader_bundle.sh`, with flatc 24.3.25. The Generated code workflow checks every week that the file is what it writes from the current stable Flutter's schema. |

## Design

How the engine is built, and why, is in [doc/design](doc/design). The
[roadmap](ROADMAP.md) says what comes next.

## Security

Report a vulnerability privately, as [SECURITY.md](SECURITY.md) describes,
not in a public issue.
