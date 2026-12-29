#!/usr/bin/env bash
# Goes through the whole check on a running Android emulator, answering "fine"
# to every step, and prints the result the app wrote. Shows that the app runs,
# not that the map is right.
#
#     phone_test/try_on_emulator.sh app.apk [pictures-folder]
#
# FROM=21 starts at step 21 and TO=9 ends after step 9, for when only some steps
# are to be tried. TOUR=short goes through the short tour. OLD=old.apk installs
# that build first, ends it with a signal, installs the new one over it and looks
# for that end in the result; both need the same key. CRASH=1 then ends the app with a signal, to see what it tells
# of that. AGAIN=4 only leaves the app that often with a map on the screen, by
# the back key, opens it again in the same process and tells of its memory.
# With NO_MAP=1 it does so without a map and with FLAT=1 with a flat one only,
# to compare. PROFILE=1 also leaves heap.pftrace beside the pictures, for
# what_stays.py.
#
# Needs an emulator that lets adb be root, such as one of a google_apis image.
set -uo pipefail

apk="$1" out="${2:-/tmp/vmap_phone_test/pictures}"
app=dev.vmap.phone_test
file=/data/data/$app/files/run.json
mkdir -p "$out"

# Without a limit a call waits for ever once the emulator is gone.
adb() { timeout 90 adb "$@"; }

for try in 1 2 3 4 5 6; do
  adb root >/dev/null 2>&1
  adb wait-for-device
  adb shell settings put global hide_error_dialogs 1 &&
    [ "$(adb shell id -u)" = 0 ] && break
  sleep 5
done
adb shell am broadcast -a android.intent.action.CLOSE_SYSTEM_DIALOGS >/dev/null
sleep 20
# A phone that has just started is busy for minutes and restarts what it shows.
for _ in $(seq 1 18); do
  load=$(adb shell cat /proc/loadavg | cut -d. -f1)
  [ "${load:-9}" -lt 4 ] && break
  sleep 10
done
echo "Load before the check: $load"
adb uninstall $app >/dev/null 2>&1
if [ -n "${OLD:-}" ]; then
  adb install "$OLD" || exit 1
else
  adb install "$apk" || exit 1
fi

picture() { adb exec-out screencap -p >"$out/$1.png"; }
value() {
  for _ in 1 2 3 4 5; do
    adb wait-for-device
    adb shell cat $file | python3 -c "import json,sys; print(json.load(sys.stdin)$1)" 2>/dev/null && return
    sleep 3
  done
}

gl_errors() {
  echo "OpenGL errors:"
  timeout 30 adb logcat -d | grep -iE "gl error|GL_INVALID|framebuffer.*(incomplete|error)" | cut -c1-240 | sort | uniq -c | head -20 || true
}
give_up() {
  gl_errors
  echo "$1"
  if ! timeout 20 adb shell true; then
    echo "The emulator does not answer any more. Its own OpenGL translator can"
    echo "crash in glBufferSubData, in up to half of the runs: try again"
    exit 2
  fi
  adb wait-for-device
  picture given-up
  adb shell 'uptime; free -m; pidof dev.vmap.phone_test; logcat -d -b crash | tail -30'
  adb shell logcat -d -b events | grep -E "relaunch|configuration_changed|wm_destroy|am_proc_died.*vmap" | tail -15
  adb shell logcat -d | grep -iE "flutter|impeller|lowmemorykiller|ANR in|died" | tail -30 | cut -c1-300
  exit 1
}

fine=""
tap() {
  local at
  for _ in 1 2 3 4 5 6 7 8; do
    adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
    at=$(adb shell cat /sdcard/ui.xml | WANTED="$1" python3 -c '
import os, re, sys
for node in re.findall(r"<node [^>]*>", sys.stdin.read()):
    name = re.search(r"(?:text|content-desc)=\"(" + os.environ["WANTED"] + r")[^\"]*\"", node)
    box = re.search(r"bounds=\"\[(\d+),(\d+)\]\[(\d+),(\d+)\]\"", node)
    if name and box and "enabled=\"true\"" in node:
        a, b, c, d = map(int, box.groups())
        print((a + c) // 2, (b + d) // 2)
        break')
    if [ -n "$at" ]; then
      [ "$1" = Fine ] && fine="$at"
      adb shell input tap $at
      return 0
    fi
    sleep 2
  done
  if [ "$1" = Fine ] && [ -n "$fine" ]; then
    echo "The screen was too busy to be read, so Fine was tapped where it was before"
    adb shell input tap $fine
    sleep 10
    return 0
  fi
  echo "No button $1"
  return 1
}

open() { adb shell am start -W -n $app/.MainActivity | grep -E "Status|TotalTime"; }

on_top() { adb shell dumpsys activity activities | grep -E "[rR]esumedActivity" | grep -q $app; }

leave() {
  for _ in 1 2 3 4 5 6; do
    adb shell input keyevent HOME
    sleep 5
    on_top || return 0
    echo "Still on the screen after Home"
  done
  adb shell am start -W -a android.settings.SETTINGS >/dev/null
  sleep 5
  ! on_top
}

crash() {
  adb shell 'kill -SEGV $(pidof dev.vmap.phone_test)'
  sleep 12
}

open
sleep 5
if [ -n "${OLD:-}" ]; then
  # Before its first map, where an emulator may be lost to an old build.
  crash
  adb install -r "$apk" || give_up "The new build does not go over the old one"
  open
  sleep 6
fi
picture start
if [ -n "${AGAIN:-}" ]; then
  rounds=() process=$(adb shell pidof $app)
  heap=/data/misc/perfetto-traces/heap.pftrace
  if [ -n "${PROFILE:-}" ]; then
    profiler=$(adb shell perfetto --background --txt -c - -o $heap <<END
buffers { size_kb: 131072 }
data_sources { config { name: "android.heapprofd" heapprofd_config {
  sampling_interval_bytes: 32768 process_cmdline: "$app"
  shmem_size_bytes: 33554432 block_client: true } } }
duration_ms: 1800000
END
    )
    echo "Heap profiler: $profiler"
    sleep 5
  fi
  for round in $(seq 0 "$AGAIN"); do
    if [ -z "${NO_MAP:-}" ]; then
      tap "Short tour" || give_up "No start in round $round"
      sleep 27
      if [ -z "${FLAT:-}" ]; then
        # On to New York, which holds the most.
        tap Fine || give_up "No answer in round $round"
        sleep 40
      fi
    fi
    picture "again-$round"
    adb shell cat $file | python3 -c '
import json, sys
print("\n".join(f for f in json.load(sys.stdin)["facts"] if f.startswith(("OPENED", "Memory when"))))'
    adb shell dumpsys meminfo $app >"$out/../mem-$round.txt"
    grep -E "TOTAL PSS|Native Heap:|Graphics:|Unknown:|Private Other:" "$out/../mem-$round.txt"
    echo "Threads: $(adb shell ls /proc/$process/task | wc -l)"
    adb shell input keyevent BACK
    sleep 40
    [ "$(adb shell pidof $app)" = "$process" ] || give_up "The process did not stay"
    on_top && give_up "The back key did not leave the app"
    all=$(adb shell dumpsys meminfo $app | grep -oE "TOTAL PSS: +[0-9]+" | grep -oE "[0-9]+")
    echo "Left $((round + 1)) times: $((all / 1024)) MB, threads $(adb shell ls /proc/$process/task | wc -l)"
    case $round in 0 | 3 | "$AGAIN")
      adb shell dumpsys meminfo -a $app | grep -v "^ *$" | head -70
      adb shell "cat /proc/$process/task/*/comm" | sed 's/[0-9]*$//' | sort | uniq -c | sort -rn
      ;;
    esac
    # What it is made of, by the names of the process's own memory map.
    adb shell cat /proc/$process/smaps | python3 -c '
import collections, re, sys
sums, count, name = collections.Counter(), collections.Counter(), ""
for line in sys.stdin:
    if head := re.match(r"[0-9a-f]+-[0-9a-f]+ \S+ \S+ \S+ \d+ *(.*)", line):
        name = re.sub(r"[0-9a-f]{6,}|\d+", "N", head[1]) or "no name"
        count[name] += 1
    elif line.startswith(("Pss:", "SwapPss:")):
        sums[name] += int(line.split()[1])
print("; ".join(f"{n} {k >> 10} MB in {count[n]}" for n, k in sums.most_common(9)))'
    rounds+=($((all / 1024)))
    open
    sleep 8
    picture "opened-$round"
  done
  echo "MB after each time the app was left: ${rounds[*]}"
  tap "Close the app" || give_up "No button to close the app"
  sleep 8
  [ "$(adb shell pidof $app)" != "$process" ] || give_up "The app did not close"
  open
  sleep 8
  picture closed
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null
  ! adb shell cat /sdcard/ui.xml | grep -q "Close the app" || give_up "The app is not new after it was closed"
  echo "Closed with its button and opened anew"
  if [ -n "${PROFILE:-}" ]; then
    adb shell kill -TERM "$(echo "$profiler" | tail -1)"
    sleep 30
    adb pull $heap "$out/../heap.pftrace"
  fi
  exit 0
fi
[ "${TOUR:-full}" = short ] && begin="Short tour" count=11 || begin="Full tour" count=27
from="${FROM:-1}"
if [ "$from" -gt 1 ]; then
  tap "$begin" || give_up "No start"
  sleep 12
  adb shell am force-stop $app
  adb shell "echo '{\"answers\":{},\"facts\":[],\"faults\":{},\"step\":$((from - 1)),\"started\":true,\"finished\":false,\"short\":false}' > $file"
  open
  sleep 5
  tap "Go on" || give_up "No way to go on"
else
  tap "$begin" || give_up "No start"
  sleep 15 # Memory is measured before the first map.
fi
sleep 12
for step in $(seq "$from" "${TO:-$count}"); do
  for _ in 1 2 3 4 5 6; do
    now=$(value '["step"]')
    [ "$now" = $((step - 2)) ] || break
    sleep 4 # A frame can take seconds here, and a tap waits for it.
  done
  [ "$now" = $((step - 1)) ] || give_up "Step $step expected, the app is at $now"
  case ${TOUR:-full}-$step in
    full-2) for x in 900 200; do adb shell input swipe 540 1400 $x 900 80; sleep 2; done ;;
    full-3)
      adb shell am force-stop $app
      open
      sleep 4
      picture resumed
      tap "Go on" || exit 1
      sleep 6
      ;;
    full-25)
      tap "Keep the map" || exit 1
      sleep 25
      adb shell cmd connectivity airplane-mode enable
      sleep 10
      ;;
    full-26)
      adb shell cmd connectivity airplane-mode disable
      sleep 8
      leave || give_up "The app did not leave the screen"
      # A slow emulator tells the app more than ten seconds late.
      sleep 20
      adb shell logcat -d | grep -E "ActivityTaskManager" | tail -8 | cut -c1-220
      open
      sleep 3
      ;;
    short-3)
      # Left in the middle of a flight, the map should draw on afterwards.
      sleep 6
      leave || give_up "The app did not leave the screen"
      sleep 20
      open
      sleep 5
      picture 03-back
      sleep 15
      ;;
    full-6 | full-9 | full-13 | full-14 | full-19 | full-21 | full-23 | full-24 | short-*) sleep 25 ;;
    full-27) sleep 65 ;;
  esac
  sleep 5
  picture "$(printf %02d "$step")"
  tap Fine || give_up "No answer to step $step"
  sleep 4
done
if [ "${TO:-$count}" -lt $count ]; then
  adb shell cat $file
  echo
  [ -n "$(adb shell pidof $app)" ] || give_up "The app is gone"
  echo "Came through step $TO"
  gl_errors
  if [ -n "${CRASH:-}" ]; then
    crash
    open
    sleep 6
    tap "Go on" || give_up "No way to go on after the crash"
    sleep 6
    picture crashed
    echo "What the app tells of a crash:"
    adb shell cat $file | python3 -c 'import json,sys; print(json.dumps(json.load(sys.stdin)["faults"], indent=1))'
  fi
  exit 0
fi
sleep 90
picture result
gl_errors
adb shell cat $file
echo
adb logcat -d | grep -iE "rendering backend|F DEBUG|FATAL|flutter *:" | head -40
finished=$(value '["finished"]') running=$(adb shell pidof $app)
echo "Finished: $finished, still running: ${running:-no}"
[ "$finished" = True ] && [ -n "$running" ] || give_up "The end is not as it should be"
faults=$(adb shell cat $file | python3 -c '
import json, re, sys
print("\n".join(f for f in json.load(sys.stdin)["faults"]
                if re.search(r"VmapError\((?!tiles)|(Flutter|Dart|Offline):", f)))')
[ -z "$faults" ] || give_up "Faults: $faults"
adb shell cat $file | python3 -c '
import json, sys
told = [f for f in json.load(sys.stdin)["facts"] if f.startswith(("Memory", "Before the first map", "OPENED", "Heights", "Ten plain", "One image", "The graphics"))]
print("\n".join(told))
sys.exit(not any("before" in f for f in told) or not any("30 s after" in f for f in told) or not any(f.startswith("Before the first map. One image") for f in told) or not any("freed" in f for f in told))' || give_up "The memory is not told"
if [ -n "${OLD:-}" ]; then
  adb shell cat $file | python3 -c '
import json, sys
told = [f for f in json.load(sys.stdin)["facts"] if f.startswith("Before this run it ended: native crash")]
print("\n".join(told))
sys.exit(not any("SIGSEGV" in f and "#0 " in f for f in told))' || give_up "The crash of the old build is not told"
fi
open
