#!/usr/bin/env bash
# Opens the main scene headless for about 300 frames and fails on any script or engine error.
# Usage: tools/ci/godot_smoke.sh /path/to/godot
set -uo pipefail
GODOT="${1:?path to the Godot 4.5 binary}"
log="$(mktemp)"
"$GODOT" --headless --quit-after 300 >"$log" 2>&1
code=$?
cat "$log"
if [ "$code" -ne 0 ]; then echo "Godot exited with $code"; exit 1; fi
if grep -qE "SCRIPT ERROR|^ERROR:" "$log"; then echo "Errors while running the main scene"; exit 1; fi
echo "Main scene ran without errors."
