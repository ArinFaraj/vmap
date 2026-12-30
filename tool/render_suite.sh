#!/usr/bin/env bash
# Runs MapLibre GL JS's render tests through vmap on macOS or Linux and
# writes a report, scored as MapLibre's own runner scores them.
#
#     tool/render_suite.sh <maplibre-gl-js checkout> [out dir] [filter] [--gpu]
#
# The filter is a comma separated list of test id prefixes, for example
# "line-width,fill-color". The checkout only needs test/integration.
# IDLE_CHECK=true also notes each test whose map, once drawn and still,
# keeps asking for frames. A map still busy after PATIENCE seconds, 20 when not
# set, is drawn as it is, with a note in results.json. SHARDS is how many
# processes share the tests, half as many as there are cores when not set, and
# PARALLEL how many tests each has going, 6 when not set. PART=2/4 draws and
# scores the second quarter of the tests, for as many machines.
#
# Linux needs what `flutter build linux` needs, and with no display, Xvfb.
set -euo pipefail

# One display for every process: two xvfb-run at once can take the same one.
if [ "$(uname -s)" = Linux ] && [ -z "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ]; then
  exec xvfb-run -a "$0" "$@"
fi

checkout=${1:?usage: tool/render_suite.sh <maplibre-gl-js checkout> [out dir] [filter] [--gpu]}
out=${2:-/tmp/vmap_render_suite}
filter=${3:-}
gpu=false
if [ "${4:-}" = "--gpu" ]; then gpu=true; fi
suite="$(cd "$checkout/test/integration" && pwd)"
port=${PORT:-2900}

# The stock server listens with a queue of 5, which drops connections
# when several tests load at once, so both servers take a longer queue.
# As MapLibre's runner, tiles under sparse204 at zoom 1 answer 204.
serve() {
  python3 -c '
import functools, http.server, sys
class Handler(http.server.SimpleHTTPRequestHandler):
    def do_GET(self):
        if "/sparse204/1-" in self.path:
            self.send_response(204)
            self.end_headers()
            return
        super().do_GET()
    def log_message(self, *args):
        pass
http.server.ThreadingHTTPServer.request_queue_size = 256
handler = functools.partial(Handler, directory=sys.argv[2])
http.server.ThreadingHTTPServer(("127.0.0.1", int(sys.argv[1])), handler).serve_forever()
' "$1" "$2" >/dev/null 2>&1 &
}
serve "$port" "$suite/assets"
server=$!
# The real-world tests read @mapbox/mvt-fixtures from a second server, as
# MapLibre's runner serves them; npm install in the checkout provides them.
fixtures="$checkout/node_modules/@mapbox/mvt-fixtures/real-world"
mvt=
if [ -d "$fixtures" ]; then
  serve 2901 "$fixtures"
  mvt=$!
fi
trap 'kill $server $mvt 2>/dev/null || true' EXIT

mkdir -p "$out"
printf '%s\n' "$filter" >"$out/filter.txt"
scope="$(cd "$(dirname "$0")" && pwd)/render_suite_out_of_scope.tsv"
exceptions="$(cd "$(dirname "$0")" && pwd)/render_suite_exceptions.tsv"
cd "$(dirname "$0")/../bench"
case "$(uname -s)" in
  Linux) platform=linux ;;
  *) platform=macos ;;
esac
# Built, then started as a plain process rather than through `open`, which
# drops the environment: VMAP_BACKGROUND keeps the app hidden, out of the
# Dock and from taking focus.
flutter build "$platform" --profile -t lib/render_suite.dart \
  >"$out/build.log" 2>&1 || {
  tail -20 "$out/build.log"
  exit 1
}
if [ "$platform" = linux ]; then
  run=(build/linux/*/profile/bundle/vmap_bench)
else
  app=$(ls -d build/macos/Build/Products/Profile/*.app | head -1)
  run=("$app/Contents/MacOS/$(basename "$app" .app)")
fi
export SUITE="$suite" OUT="$out" FILTER="$filter" OUT_OF_SCOPE="$scope" \
  EXCEPTIONS="$exceptions" PORT="$port" GPU="$gpu" VMAP_BACKGROUND=1
# One process draws with a single thread of Dart, which is what the tests wait
# for, so several share them where there are cores for it.
cores=$(getconf _NPROCESSORS_ONLN)
here=${SHARDS:-$((cores > 3 ? cores / 2 : 1))}
part=${PART:-1/1}
export SHARDS=$((here * ${part#*/}))
rm -f "$out"/results.*json
shards=()
SCORE=
for ((i = ${part%/*} - 1; i < SHARDS; i += ${part#*/})); do
  SCORE+="${SCORE:+,}$i"
  SHARD=$i "${run[@]}" >"$out/run.$i.log" 2>&1 &
  shards+=($!)
done
for shard in "${shards[@]}"; do wait "$shard" || true; done
SCORE=$SCORE "${run[@]}" >"$out/run.log" 2>&1 || true
grep -E '^(flutter: )?(render suite|in scope|must pass|must pass but failed):' "$out/run.log" || {
  tail -n 20 "$out"/run.*log
  exit 1
}
echo "report: $out/index.html"
