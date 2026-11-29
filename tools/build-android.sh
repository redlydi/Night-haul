#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
: "${ANDROID_SDK_ROOT:?Set ANDROID_SDK_ROOT to your Android SDK}"
: "${JAVA_HOME:?Set JAVA_HOME to your JDK}"
GODOT_BIN="${GODOT_BIN:-godot}"
export XDG_CONFIG_HOME="${NIGHT_HAUL_BUILD_CONFIG:-$PWD/.godot/android-config}"
mkdir -p "$XDG_CONFIG_HOME/godot" build/android

# The shared debug key is generated on first use. No signing secrets live in Git.
key="${GODOT_ANDROID_KEYSTORE_DEBUG_PATH:-$PWD/.godot/night-haul-debug.keystore}"
export GODOT_ANDROID_KEYSTORE_DEBUG_PATH="$key" GODOT_ANDROID_KEYSTORE_DEBUG_USER=androiddebugkey GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD=android
if [[ ! -f "$key" ]]; then
  mkdir -p "$(dirname "$key")"
  keytool -genkeypair -noprompt -keystore "$key" -storepass android -keypass android \
    -alias androiddebugkey -dname 'CN=Android Debug,O=Android,C=US' -keyalg RSA -keysize 2048 -validity 10000
fi
cat > "$XDG_CONFIG_HOME/godot/editor_settings-4.5.tres" <<SETTINGS
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/android_sdk_path = "$ANDROID_SDK_ROOT"
export/android/java_sdk_path = "$JAVA_HOME"
export/android/debug_keystore = "$key"
export/android/debug_keystore_user = "androiddebugkey"
export/android/debug_keystore_pass = "android"
SETTINGS

run_godot() {
  local log
  log="$(mktemp)"
  if ! "$GODOT_BIN" --headless "$@" >"$log" 2>&1; then
    cat "$log"
    rm -f "$log"
    return 1
  fi
  cat "$log"
  if grep -Eq '(^|[[:space:]])(SCRIPT ERROR|ERROR):' "$log"; then
    rm -f "$log"
    return 1
  fi
  rm -f "$log"
}

run_godot --editor --import --quit
run_godot --script tests/drive_test.gd
run_godot --script tests/spatial_test.gd
run_godot --script tests/radio_test.gd
run_godot --script tests/last_transmission_test.gd
run_godot --export-debug Android build/android/Night-Haul.apk
test -s build/android/Night-Haul.apk
tools/check-apk-boot.sh build/android/Night-Haul.apk
"$ANDROID_SDK_ROOT/build-tools/35.0.0/apksigner" verify --verbose build/android/Night-Haul.apk
aapt="$ANDROID_SDK_ROOT/build-tools/35.0.0/aapt"
manifest="$("$aapt" dump xmltree build/android/Night-Haul.apk AndroidManifest.xml)"
badging="$("$aapt" dump badging build/android/Night-Haul.apk)"
if [[ "$manifest" == *android.permission.INTERNET* ]]; then
  echo "Offline APK must not request INTERNET permission" >&2
  exit 1
fi
[[ "$manifest" == *'android:screenOrientation(0x0101001e)=(type 0x10)0x0'* ]]
[[ "$badging" == *"native-code: 'arm64-v8a' 'x86_64'"* ]]
