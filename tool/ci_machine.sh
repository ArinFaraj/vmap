#!/usr/bin/env bash
# Keeps a machine of CI's as a folder that is ready in seconds: Flutter without
# what Linux and the web do not build with, the packages of every folder, the
# system's packages as plain files, MapLibre's render tests and Vulkan's host.
# Used by .github/actions/setup, on Linux only; tool/setup_linux.sh is for a
# machine of one's own.
#
#     tool/ci_machine.sh key <Flutter version>   names what the folder is made of
#     tool/ci_machine.sh make <dir>              fills it, Flutter on the PATH
#     tool/ci_machine.sh use <dir>               makes a machine of it
set -euo pipefail
cd "$(dirname "$0")/.."

case $1 in
  key)
    # Not the packages, of which `flutter pub get` fetches the few that changed.
    made=$(cat tool/ci_machine.sh tool/setup_linux.sh tool/maplibre_tests.sh |
      sha256sum | cut -c1-16)
    echo "machine-${ImageOS:-linux}-${ImageVersion:-0}-$2-$made"
    ;;

  make)
    dir=$2
    mkdir -p "$dir"
    export PUB_CACHE="$dir/pub-cache" XDG_CACHE_HOME="$dir/cache"
    before=$(mktemp)
    sleep 1
    tool/setup_linux.sh
    sudo find /usr /etc -xdev \( -type f -o -type l \) -newercc "$before" \
      ! -path '/usr/share/doc/*' ! -path '/usr/share/man/*' \
      ! -path '/usr/share/locale/*' ! -path '/etc/ld.so.cache' -print0 |
      sudo tar cf "$dir/system.tar" --null -T -

    from=$(dirname "$(dirname "$(readlink -f "$(command -v flutter)")")")
    mkdir -p "$dir/flutter"
    tar c -C "$from" --exclude=./.git --exclude=./dev --exclude=./examples \
      --exclude='./bin/cache/artifacts/engine/android-*' \
      --exclude='./bin/cache/artifacts/engine/windows-*' \
      --exclude='./bin/cache/artifacts/engine/ios*' \
      --exclude='./bin/cache/artifacts/engine/darwin-*' \
      --exclude='./bin/cache/downloads' --exclude='*.sym' \
      --exclude='./bin/cache/dart-sdk/bin/*san' \
      --exclude='./bin/cache/dart-sdk/bin/resources/devtools' \
      . | tar x -C "$dir/flutter"
    # Flutter asks git which version it is.
    revision=$(git -C "$from" rev-parse HEAD)
    version=$(sed -nE 's/.*"frameworkVersion": "([^"]*)".*/\1/p' "$from/bin/cache/flutter.version.json")
    git -C "$dir/flutter" init -q -b stable
    git -C "$dir/flutter" remote add origin https://github.com/flutter/flutter.git
    git -C "$dir/flutter" fetch -q --depth 1 "$from" "$revision" ||
      git -C "$dir/flutter" fetch -q --depth 1 origin "$revision"
    git -C "$dir/flutter" reset -q "$revision"
    git -C "$dir/flutter" tag -f "$version" >/dev/null
    rm -rf "$dir/pub-cache/_temp"
    du -sh "$dir"/* | sort -h
    ;;

  use)
    dir=$2
    sudo tar xf "$dir/system.tar" -C / --keep-directory-symlink
    sudo ldconfig
    {
      echo "PUB_CACHE=$dir/pub-cache"
      echo "XDG_CACHE_HOME=$dir/cache"
      echo "FLUTTER_ROOT=$dir/flutter"
    } >>"${GITHUB_ENV:?}"
    echo "$dir/flutter/bin" >>"${GITHUB_PATH:?}"
    ;;
esac
