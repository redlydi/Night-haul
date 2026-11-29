#!/usr/bin/env bash
set -euo pipefail
apk="${1:?Pass an Android APK}"
godot="${GODOT_BIN:-godot}"
pack="$(mktemp -d)"
radio_probe="$(realpath "$(dirname "$0")/../tests/radio_output_test.gd")"
trap 'rm -rf "$pack"' EXIT
# The Android exporter stores the sparse PCK index and its files under assets/.
# Boot from a separate directory so source resources cannot mask an incomplete APK.
unzip -q "$apk" 'assets/*' -d "$pack"
(
  cd "$pack/assets"
  "$godot" --headless --path . --main-pack assets.sparsepck --quit-after 8
) >"$pack/boot.log" 2>&1
cat "$pack/boot.log"
if grep -Eq '(^|[[:space:]])(SCRIPT ERROR|ERROR):' "$pack/boot.log"; then
  exit 1
fi
grep -Fq 'Night Haul: main scene ready' "$pack/boot.log"

(
  cd "$pack/assets"
  "$godot" --headless --path . --main-pack assets.sparsepck --script "$radio_probe"
) >"$pack/radio.log" 2>&1 || { cat "$pack/radio.log"; exit 1; }
cat "$pack/radio.log"
if grep -Eq '(^|[[:space:]])(SCRIPT ERROR|ERROR):' "$pack/radio.log"; then
  exit 1
fi
grep -Fq 'Night Haul radio Master RMS:' "$pack/radio.log"
