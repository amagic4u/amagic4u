#!/usr/bin/env bash
# Build and verify the debug APK. Usage: tools/build_apk.sh [output.apk]
# Requires: godot 4.8-stable on PATH, export templates 4.8.stable, Android SDK at /opt/android-sdk,
# debug keystore configured in the editor settings. No secrets are stored in this repository.
set -euo pipefail
cd "$(dirname "$0")/.."
OUT="${1:-build/living-core-m1.apk}"
BT=/opt/android-sdk/build-tools/36.1.0
mkdir -p "$(dirname "$OUT")"
rm -f "$OUT" "$OUT.idsig"

echo "== logic test =="
godot --headless --path . -s tests/test_m1.gd

echo "== import + export =="
godot --headless --path . --import >/dev/null 2>&1 || true
godot --headless --path . --export-debug "Android" "$OUT"

echo "== verify =="
test -s "$OUT"
ls -la "$OUT"
"$BT/aapt2" dump badging "$OUT" | grep -E "^(package|sdkVersion|targetSdkVersion|application-label:|native-code)"
"$BT/apksigner" verify --verbose "$OUT" | head -5
echo "BUILD OK: $OUT"
