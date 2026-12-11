#!/usr/bin/env bash
# Boot the real game scene headless, fast-forward 300 ticks with AutoPlayer, run 120 frames.
# Fails on any Godot error or if the startup line is missing.
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
LOG="$(mktemp -t civg-smoke)"
trap '/bin/rm -f "$LOG"' EXIT
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true
set +e
"$GODOT" --headless --path . --quit-after 120 -- --seed=1 --ticks=300 --autoplay --speed=4 2>&1 | tee "$LOG"
status=${PIPESTATUS[0]}
set -e
if grep -qE '^(SCRIPT ERROR|ERROR):' "$LOG"; then echo "SMOKE FAILED: Godot reported errors"; exit 1; fi
if [ "$status" -ne 0 ]; then echo "SMOKE FAILED: exit code $status"; exit 1; fi
if ! grep -q '^CivGenesis started:' "$LOG"; then echo "SMOKE FAILED: game did not start"; exit 1; fi
echo "SMOKE PASSED"
