#!/usr/bin/env bash
# Builds the debug-signed Android APK: stages a copy of the project (art packed in as plain files, see
# stage_project.py), imports it and exports the "Android" preset.
#   tools/android/build_apk.sh [out.apk]
# Needs: Godot 4.7.2 (GODOT, default "godot") with its export templates installed, a JDK 17 and an Android SDK with
# build-tools (apksigner) and platform-tools, set in Godot's editor settings or through JAVA_HOME / ANDROID_HOME.
# Signing: tools/android/debug.keystore (a debug key, password "android", committed on purpose so every build, from
# CI or a laptop, has the same signature and installs over the last one without wiping saves). Set
# GODOT_ANDROID_KEYSTORE_DEBUG_PATH/_USER/_PASSWORD to use another key.
set -euo pipefail
GODOT=${GODOT:-godot}
PYTHON=${PYTHON:-python3}
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
STAGE=${STAGE:-$ROOT/build/android_stage}
OUT=${1:-$ROOT/build/android/path-of-champions-android.apk}
case "$OUT" in /*) ;; *) OUT="$PWD/$OUT" ;; esac
export GODOT_ANDROID_KEYSTORE_DEBUG_PATH=${GODOT_ANDROID_KEYSTORE_DEBUG_PATH:-$ROOT/tools/android/debug.keystore}
export GODOT_ANDROID_KEYSTORE_DEBUG_USER=${GODOT_ANDROID_KEYSTORE_DEBUG_USER:-androiddebugkey}
export GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD=${GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD:-android}
mkdir -p "$(dirname "$OUT")"
"$PYTHON" "$ROOT/tools/android/stage_project.py" "$STAGE" "$ROOT"
# The first import can report errors for scripts it has not cached yet; the export below is what must succeed.
"$GODOT" --headless --path "$STAGE" --import > "$STAGE/import.log" 2>&1 || true
"$GODOT" --headless --path "$STAGE" --export-debug "Android" "$OUT" 2>&1 | tee "$STAGE/export.log" | grep -vE "^ADDING:|^\s*$" || true
if [ ! -s "$OUT" ]; then
	echo "APK export failed; see $STAGE/export.log" >&2
	exit 1
fi
# The pictures must be inside (a missing art folder would silently fall back to drawn art).
PICS=$(unzip -l "$OUT" | grep -cE "assets/art/.*\.(jpg|png|webp)\.import$" || true)
if command -v apksigner > /dev/null; then
	apksigner verify --print-certs "$OUT" | grep -m1 "certificate SHA-256" || true
fi
echo "Built $OUT ($(du -h "$OUT" | cut -f1), $PICS pictures)"
if [ "$PICS" -lt 1 ]; then
	echo "The APK has no art pictures" >&2
	exit 1
fi
