#!/usr/bin/env bash
# Headless unit tests for the game rules. Usage: tools/run-tests.sh
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "${BLOOM_TOOLS:-$HOME/.bloom-tools}/env.sh"
cd "$ROOT/godot"
"$GODOT_BIN" --headless --import >/dev/null 2>&1 || true
out="$("$GODOT_BIN" --headless -s tests/run_tests.gd 2>&1)" || { echo "$out" | grep -E "FAIL|tests:|SCRIPT ERROR|Parse Error" ; exit 1; }
echo "$out" | grep -E "tests:"
