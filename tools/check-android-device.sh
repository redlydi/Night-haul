#!/usr/bin/env bash
set -euo pipefail

apk="${1:?Pass the new APK}"
previous="${2:-}"
package=com.redlydi.nighthaul
activity="$package/com.godot.game.GodotApp"
out="${ANDROID_TEST_OUTPUT:-build/android-device}"
mkdir -p "$out"
raw="$(mktemp)"
trap 'rm -f "$raw"; adb logcat -d -v threadtime > "$out/last-logcat.txt" 2>&1 || true' EXIT
# Dismiss Android's first-use immersive prompt before measuring app input.
adb shell settings put secure immersive_mode_confirmations confirmed
adb shell input keyevent KEYCODE_WAKEUP

launch() {
  adb shell am force-stop "$package"
  adb logcat -c
  adb shell am start -W -n "$activity"
}

wait_for_log() {
  local pattern="$1"
  for _ in {1..48}; do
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
  wait_for_log 'Night Haul: main scene ready'
  adb logcat -d -v threadtime > "$out/previous-apk-logcat.txt"
  adb exec-out screencap -p > "$out/previous-apk.png"
  adb install -r "$apk"
  echo "Night Haul: previous APK launched and update installed in place"
else
  adb install "$apk"
fi

check_screen() {
  local name="$1" physical_width="$2" logical_width="$3"
  adb shell wm size "720x$physical_width"
  launch
  wait_for_log 'Night Haul: main scene ready \(gl_compatibility\)'
  wait_for_log "Night Haul: title drawn at \($logical_width(\.0+)?, 540(\.0+)?\)"
  sleep 2
  adb exec-out screencap -p > "$out/title-$name.png"
  adb shell input tap "$((physical_width / 2))" 510
  wait_for_log 'Night Haul: drive drawn'
  adb shell input tap 48 48
  wait_for_log 'Night Haul: ignition on'
  wait_for_log 'Night Haul: truck underway'
  adb exec-out screencap -p > "$out/drive-$name.png"
  adb exec-out screencap > "$raw"
  adb shell input tap "$((physical_width - 119))" 48
  wait_for_log 'Night Haul: radio playing'
  wait_for_log 'Night Haul: radio signal reached mix'
  adb shell input tap "$((physical_width - 48))" 181
  wait_for_log 'Night Haul: radio tuned'
  adb exec-out screencap -p > "$out/radio-$name.png"
  adb shell input tap "$((physical_width - 48))" 48
  wait_for_log 'Night Haul: VHS STRONG'
  adb shell input tap "$((physical_width - 48))" 48
  wait_for_log 'Night Haul: VHS OFF'
  adb shell input tap "$((physical_width - 48))" 48
  wait_for_log 'Night Haul: VHS SUBTLE'
  adb logcat -d -v threadtime > "$out/logcat-$name.txt"
  if grep -E 'SCRIPT ERROR|FATAL EXCEPTION|Failed to load script|Preload file .* does not exist|[[:alnum:]_]*ShaderGLES3: Program linking failed|Shader compilation failed' "$out/logcat-$name.txt"; then
    return 1
  fi
  # Screen capture confirms Android really applied the requested landscape size.
  python3 - "$physical_width" "$raw" "$out/title-$name.png" "$out/drive-$name.png" <<'PY'
import struct
import sys

width = int(sys.argv[1])
for path in sys.argv[3:]:
    with open(path, "rb") as image:
        header = image.read(24)
    assert header[:8] == b"\x89PNG\r\n\x1a\n", path
    assert struct.unpack(">II", header[16:24]) == (width, 720), path

with open(sys.argv[2], "rb") as image:
    data = image.read()
assert struct.unpack_from("<3I", data) in [(width, 720, 1), (width, 720, 2)]
pixel_offset = len(data) - width * 720 * 4
assert pixel_offset in (12, 16), pixel_offset
# Sample inside either edge, far beyond the old 16:9 letterbox at 20:9.
for x in (12, width - 13):
    rgb = {data[i:i + 3] for y in range(0, 720, 3)
           for i in [pixel_offset + (y * width + x) * 4]}
    assert len(rgb) > 12, f"Flat or letterboxed gameplay frame at x={x}"
PY
  echo "Night Haul: $name title and gameplay rendered"
}

check_screen 16x9 1280 960
check_screen 20x9 1600 1200
adb shell wm size reset
