#!/usr/bin/env bash
set -euo pipefail
apk="${1:?Pass an Android APK}"
godot="${GODOT_BIN:-godot}"
pack="$(mktemp -d)"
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
