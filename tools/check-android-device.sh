#!/usr/bin/env bash
set -euo pipefail

apk="${1:?Pass the new APK}"
previous="${2:-}"
package=com.redlydi.nighthaul
activity="$package/com.godot.game.GodotApp"
out="${ANDROID_TEST_OUTPUT:-build/android-device}"
mkdir -p "$out"
trap 'adb logcat -d -v threadtime > "$out/last-logcat.txt" 2>&1 || true' EXIT

launch() {
  adb shell am force-stop "$package"
  adb logcat -c
  adb shell am start -W -n "$activity"
}

wait_for_log() {
  local pattern="$1"
  for _ in {1..30}; do
    if adb logcat -d -v brief | grep -E "$pattern" > /dev/null; then
      return
    fi
    sleep 1
  done
  echo "Missing Android log marker: $pattern" >&2
  return 1
}

if [[ -f "$previous" ]]; then
  adb install "$previous"
  launch
  wait_for_log 'Preload file .* does not exist'
  adb logcat -d -v threadtime > "$out/previous-apk-logcat.txt"
  adb exec-out screencap -p > "$out/previous-apk.png"
  adb install -r "$apk"
  echo "Night Haul: previous APK failure reproduced and update installed in place"
else
  adb install "$apk"
fi

check_screen() {
  local name="$1" physical_width="$2" logical_width="$3"
  adb shell wm size "720x$physical_width"
  launch
  wait_for_log 'Night Haul: main scene ready \(gl_compatibility\)'
  wait_for_log "Night Haul: title drawn at \($logical_width(\.0+)?, 540(\.0+)?\)"
  adb exec-out screencap -p > "$out/title-$name.png"
  adb shell input tap "$((physical_width / 2))" 510
  wait_for_log 'Night Haul: drive drawn'
  adb exec-out screencap -p > "$out/drive-$name.png"
  adb logcat -d -v threadtime > "$out/logcat-$name.txt"
  if grep -E 'SCRIPT ERROR|FATAL EXCEPTION|Failed to load script|Preload file .* does not exist' "$out/logcat-$name.txt"; then
    return 1
  fi
  # Screen capture confirms Android really applied the requested landscape size.
  python3 - "$physical_width" "$out/title-$name.png" "$out/drive-$name.png" <<'PY'
import struct
import sys

width = int(sys.argv[1])
for path in sys.argv[2:]:
    with open(path, "rb") as image:
        header = image.read(24)
    assert header[:8] == b"\x89PNG\r\n\x1a\n", path
    assert struct.unpack(">II", header[16:24]) == (width, 720), path
PY
  echo "Night Haul: $name title and gameplay rendered"
}

check_screen 16x9 1280 960
check_screen 20x9 1600 1200
adb shell wm size reset
