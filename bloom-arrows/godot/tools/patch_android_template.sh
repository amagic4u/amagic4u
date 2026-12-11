#!/bin/bash
# The AdMob AARs need compileSdk 35, but Godot 4.4.1's Gradle template (godot/android/build, git-ignored) uses 34.
# Run once after installing the Android build template. Safe to repeat.
set -e
cd "$(dirname "$0")/../android/build"
sed -i 's/compileSdk         : 34,/compileSdk         : 35,/' config.gradle
grep -q "suppressUnsupportedCompileSdk" gradle.properties || echo "android.suppressUnsupportedCompileSdk=35" >> gradle.properties
grep -n "compileSdk" config.gradle | head -2
