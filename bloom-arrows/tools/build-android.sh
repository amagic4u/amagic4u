#!/usr/bin/env bash
# Usage: tools/build-android.sh <apk|aab> [debug|release]   (default: apk debug)
# Output: build/BloomArrows-<debug|release>.<apk|aab>
# Release signing reads GODOT_ANDROID_KEYSTORE_RELEASE_PATH / _USER / _PASSWORD from the environment (never commit them).
set -euo pipefail
FORMAT="${1:-apk}"; MODE="${2:-debug}"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PROJ="$ROOT/godot"
TOOLS="${BLOOM_TOOLS:-$HOME/.bloom-tools}"
[ -f "$TOOLS/env.sh" ] || { echo "Run tools/setup-android-build.sh first" >&2; exit 2; }
# shellcheck disable=SC1090
source "$TOOLS/env.sh"

case "$FORMAT" in apk|aab) ;; *) echo "format must be apk or aab" >&2; exit 2;; esac
case "$MODE" in debug|release) ;; *) echo "mode must be debug or release" >&2; exit 2;; esac

if [ "$MODE" = "release" ]; then
  : "${GODOT_ANDROID_KEYSTORE_RELEASE_PATH:?set GODOT_ANDROID_KEYSTORE_RELEASE_PATH}"
  : "${GODOT_ANDROID_KEYSTORE_RELEASE_USER:?set GODOT_ANDROID_KEYSTORE_RELEASE_USER}"
  : "${GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD:?set GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD}"
fi

grep -q '^textures/vram_compression/import_etc2_astc=true' "$PROJ/project.godot" || {
  echo "project.godot needs rendering/textures/vram_compression/import_etc2_astc=true (Godot silently refuses to export otherwise)" >&2; exit 3; }

# AAB needs the gradle build template installed in the project (done once, git-ignored).
PRESET_NAME="Android"
if [ "$FORMAT" = "aab" ]; then
  PRESET_NAME="Android AAB"
  if [ ! -f "$PROJ/android/build/build.gradle" ]; then
    mkdir -p "$PROJ/android/build"
    unzip -oq "${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/4.4.1.stable/android_source.zip" -d "$PROJ/android/build"
    printf '4.4.1.stable' > "$PROJ/android/.build_version"
    touch "$PROJ/android/build/.gdignore"
  fi
fi

mkdir -p "$ROOT/build"
OUT="$ROOT/build/BloomArrows-$MODE.$FORMAT"
rm -f "$OUT"
cd "$PROJ"
"$GODOT_BIN" --headless --import >/dev/null 2>&1 || true
"$GODOT_BIN" --headless "--export-$MODE" "$PRESET_NAME" "$OUT"
[ -s "$OUT" ] || { echo "export produced no file: $OUT" >&2; exit 4; }
if [ "$FORMAT" = "apk" ]; then
  "$ANDROID_HOME/build-tools/35.0.1/apksigner" verify --verbose "$OUT" 2>&1 | grep -E "^Verifies|Verified using v[0-9]" || true
fi
echo "OK: $OUT ($(du -h "$OUT" | cut -f1))"
