cd "$(dirname "$0")/../example" || exit 1
for n in 1 2 3 4 5 6; do
  adb logcat -G 16M; adb logcat -c
  timeout 150 flutter test integration_test -d emulator-5554 > "$RUNNER_TEMP/draws.txt" 2>&1
  code=$?
  adb logcat -d > "$RUNNER_TEMP/log.txt"
  echo "::notice::RUN $n exit $code engines $(grep -c 'Impeller rendering backend' "$RUNNER_TEMP/log.txt") services $(grep -c 'Dart VM service is listening' "$RUNNER_TEMP/log.txt") $(grep -m1 -o 'map_draws: .*' "$RUNNER_TEMP/draws.txt")"
  if [ $code != 0 ]; then
    grep -E 'vmap_example|Impeller rendering|Dart VM service|wm_|ActivityTaskManager|onfigChange|verlay' "$RUNNER_TEMP/log.txt" | cut -c1-260 | head -60
    adb logcat -b events -d | grep -E 'wm_.*vmap|configuration_changed|wm_relaunch' | cut -c1-260 | tail -30
  fi
done
