#!/usr/bin/env bash
# Builds the check of this checkout as a release app for arm64 phones.
#
#     phone_test/build.sh [out-folder] [key.jks]
#
# The key is made when the file is missing. Keep it: a phone takes an update
# only when it is signed with the same key. ABI=android-x64 builds for an
# emulator, LIGHT_MAP=1024 with a light map that wide. Needs the Android SDK, and network for the first build.
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
out="$(mkdir -p "${1:-/tmp/vmap_phone_test}" && cd "${1:-/tmp/vmap_phone_test}" && pwd)"
key="$(realpath -m "${2:-$out/phone-test-key.jks}")"
abi="${ABI:-android-arm64}"
commit="$(git -C "$here" rev-parse --short HEAD)"

export PHONE_TEST_KEY="$key" PHONE_TEST_KEY_PASSWORD="${PHONE_TEST_KEY_PASSWORD:-phone-test}"
if [ ! -f "$key" ]; then
  keytool -genkeypair -keystore "$key" -alias phone_test -keyalg RSA \
    -keysize 2048 -validity 3650 -dname "CN=vmap phone test" \
    -storepass "$PHONE_TEST_KEY_PASSWORD" -keypass "$PHONE_TEST_KEY_PASSWORD"
fi

rm -rf "$here/../build/shaderbundles" "$here/../vmap_scene/build/shaderbundles"
(cd "$here/.." && flutter pub get >/dev/null && dart run tool/build_web_worker.dart)
cd "$here"
flutter clean >/dev/null
flutter pub get >/dev/null
flutter build apk --release --target-platform "$abi" \
  --build-number "$(git rev-list --count HEAD)" \
  --dart-define=COMMIT="$commit" ${LONG:+--dart-define=LONG="$LONG"} ${WITHOUT:+--dart-define=WITHOUT="$WITHOUT"} \
  ${LIGHT_MAP:+--dart-define=VMAP_LIGHT_MAP="$LIGHT_MAP"}
cp build/app/outputs/flutter-apk/app-release.apk "$out/vmap-phone-test-$commit-${abi#android-}.apk"
ls -l "$out/vmap-phone-test-$commit-${abi#android-}.apk"
