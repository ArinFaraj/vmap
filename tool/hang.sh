cd "$(dirname "$0")/../example" || exit 1
adb root; sleep 3; adb wait-for-device
adb logcat -G 16M; adb logcat -c
timeout 420 flutter test integration_test -d emulator-5554 > "$RUNNER_TEMP/draws.txt" 2>&1 &
run=$!
for i in $(seq 1 80); do sleep 5; kill -0 $run 2>/dev/null || break; grep -q "Installing" "$RUNNER_TEMP/draws.txt" && break; done
for i in $(seq 1 12); do sleep 5; kill -0 $run 2>/dev/null || break; done
echo "=== output"; tail -40 "$RUNNER_TEMP/draws.txt" | cut -c1-300
if kill -0 $run 2>/dev/null; then
  echo "=== HANGS"
  app=$(adb shell ps -A -o PID,NAME | grep -i vmap | awk '{print $1}' | head -1)
  echo "pid $app"; adb shell top -H -b -n 1 -p "$app" | head -25
  for n in 1 2; do echo "=== stacks $n"; adb shell debuggerd -b "$app" | grep -A28 -E '"(1\.ui|1\.raster|1\.io|io\.flutter|main|[a-z.]*vmap[a-z.]*|[^"]*Render[^"]*)"|\.ui|\.raster|\.io' | cut -c1-200 | head -170; sleep 5; done
fi
echo "=== log"; adb logcat -d | grep -iE 'flutter|impeller|egl|gles|ANR|vmap|DEBUG' | grep -v 'I/adbd' | cut -c1-300 | tail -120
kill $run 2>/dev/null; true
