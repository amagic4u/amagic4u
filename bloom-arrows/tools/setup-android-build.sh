#!/usr/bin/env bash
# Installs everything needed to build Android APK/AAB with Godot 4.4.1 headless (Ubuntu 22.04/24.04, root or sudo).
# Idempotent. Tools dir: $BLOOM_TOOLS (default $HOME/.bloom-tools). Network hosts: github.com, dl.google.com,
# services.gradle.org, maven.google.com, repo.maven.apache.org, apt mirrors.
set -euo pipefail

GODOT_VER="4.4.1"
GODOT_TAG="${GODOT_VER}-stable"
BASE_URL="https://github.com/godotengine/godot-builds/releases/download/${GODOT_TAG}"
CMDLINE_TOOLS_ZIP="commandlinetools-linux-11076708_latest.zip"
TOOLS="${BLOOM_TOOLS:-$HOME/.bloom-tools}"
SDK="$TOOLS/android-sdk"
GODOT_BIN="$TOOLS/godot/Godot_v${GODOT_TAG}_linux.x86_64"
TPL_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/${GODOT_VER}.stable"
SUDO=""; [ "$(id -u)" -eq 0 ] || SUDO="sudo"

log() { printf '[setup] %s\n' "$*"; }

log "1/6 apt packages (JDK 17, unzip, curl)"
if ! dpkg -s openjdk-17-jdk-headless unzip curl >/dev/null 2>&1; then
  $SUDO apt-get update -qq
  $SUDO apt-get install -y --no-install-recommends openjdk-17-jdk-headless unzip curl ca-certificates
fi
JAVA_HOME_DIR="$(dirname "$(dirname "$(readlink -f "$(command -v javac)")")")"
for d in /usr/lib/jvm/java-17-openjdk-*; do [ -x "$d/bin/javac" ] && JAVA_HOME_DIR="$d"; done

mkdir -p "$TOOLS/godot" "$TOOLS/dl"

log "2/6 Godot ${GODOT_VER} editor binary (sha512 verified)"
if [ ! -x "$GODOT_BIN" ]; then
  f="Godot_v${GODOT_TAG}_linux.x86_64.zip"
  curl -fsSL -o "$TOOLS/dl/$f" "$BASE_URL/$f"
  curl -fsSL -o "$TOOLS/dl/SHA512-SUMS.txt" "$BASE_URL/SHA512-SUMS.txt"
  (cd "$TOOLS/dl" && grep " $f\$" SHA512-SUMS.txt | sha512sum -c -)
  unzip -oq "$TOOLS/dl/$f" -d "$TOOLS/godot"
  chmod +x "$GODOT_BIN"
fi

log "3/6 Godot export templates (android only)"
if [ ! -f "$TPL_DIR/android_debug.apk" ] || [ ! -f "$TPL_DIR/android_source.zip" ]; then
  f="Godot_v${GODOT_TAG}_export_templates.tpz"
  [ -f "$TOOLS/dl/$f" ] || curl -fsSL -o "$TOOLS/dl/$f" "$BASE_URL/$f"
  (cd "$TOOLS/dl" && grep " $f\$" SHA512-SUMS.txt | sha512sum -c -) 2>/dev/null || {
    curl -fsSL -o "$TOOLS/dl/SHA512-SUMS.txt" "$BASE_URL/SHA512-SUMS.txt"
    (cd "$TOOLS/dl" && grep " $f\$" SHA512-SUMS.txt | sha512sum -c -)
  }
  mkdir -p "$TPL_DIR" "$TOOLS/dl/tpl"
  unzip -oq "$TOOLS/dl/$f" 'templates/android*' 'templates/version.txt' -d "$TOOLS/dl/tpl"
  cp "$TOOLS/dl/tpl/templates/"* "$TPL_DIR/"
  rm -rf "$TOOLS/dl/tpl" "$TOOLS/dl/$f"
fi

log "4/6 Android SDK (cmdline-tools, platform-tools, platform 35, build-tools 35.0.1)"
if [ ! -x "$SDK/build-tools/35.0.1/apksigner" ] || [ ! -d "$SDK/platforms/android-35" ]; then
  mkdir -p "$SDK/cmdline-tools"
  if [ ! -x "$SDK/cmdline-tools/latest/bin/sdkmanager" ]; then
    curl -fsSL -o "$TOOLS/dl/cmdline.zip" "https://dl.google.com/android/repository/$CMDLINE_TOOLS_ZIP"
    rm -rf "$TOOLS/dl/cl" && mkdir -p "$TOOLS/dl/cl" && unzip -q "$TOOLS/dl/cmdline.zip" -d "$TOOLS/dl/cl"
    rm -rf "$SDK/cmdline-tools/latest" && mv "$TOOLS/dl/cl/cmdline-tools" "$SDK/cmdline-tools/latest"
  fi
  export JAVA_HOME="$JAVA_HOME_DIR"
  yes | "$SDK/cmdline-tools/latest/bin/sdkmanager" --sdk_root="$SDK" --licenses >/dev/null 2>&1 || true
  "$SDK/cmdline-tools/latest/bin/sdkmanager" --sdk_root="$SDK" "platform-tools" "platforms;android-35" "build-tools;35.0.1" >/dev/null
fi

log "5/6 debug keystore (Android debug only, never use for release)"
DEBUG_KS="$TOOLS/debug.keystore"
if [ ! -f "$DEBUG_KS" ]; then
  "$JAVA_HOME_DIR/bin/keytool" -genkeypair -keystore "$DEBUG_KS" -storepass android -keypass android \
    -alias androiddebugkey -keyalg RSA -keysize 2048 -validity 10000 \
    -dname "CN=Android Debug,O=Android,C=US" >/dev/null 2>&1
fi

log "6/6 Godot editor settings (java/sdk paths) + env file"
CFG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/godot"; CFG="$CFG_DIR/editor_settings-4.4.tres"
mkdir -p "$CFG_DIR"
[ -f "$CFG" ] || printf '[gd_resource type="EditorSettings" format=3]\n\n[resource]\n' > "$CFG"
set_setting() { # key value
  if grep -q "^$1 = " "$CFG"; then sed -i "s#^$1 = .*#$1 = \"$2\"#" "$CFG"; else printf '%s = "%s"\n' "$1" "$2" >> "$CFG"; fi
}
set_setting export/android/java_sdk_path "$JAVA_HOME_DIR"
set_setting export/android/android_sdk_path "$SDK"
# Debug keystore is passed by env vars only (setting it in both places makes Godot reject the config).
sed -i '/^export\/android\/debug_keystore/d' "$CFG"

cat > "$TOOLS/env.sh" <<ENVEOF
export BLOOM_TOOLS="$TOOLS"
export JAVA_HOME="$JAVA_HOME_DIR"
export ANDROID_HOME="$SDK"
export GODOT_BIN="$GODOT_BIN"
export GODOT_ANDROID_KEYSTORE_DEBUG_PATH="$DEBUG_KS"
export GODOT_ANDROID_KEYSTORE_DEBUG_USER="androiddebugkey"
export GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD="android"
ENVEOF
log "done. Next: source $TOOLS/env.sh  (build-android.sh does this automatically)"
