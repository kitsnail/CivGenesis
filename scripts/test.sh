#!/usr/bin/env bash
# Run all unit tests headless. Usage: scripts/test.sh [name-filter]
# Fails if any test fails OR Godot printed any SCRIPT ERROR / ERROR line
# (Godot does not abort a test on runtime errors, so we must grep for them).
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
LOG="$(mktemp -t civg-test)"
trap '/bin/rm -f "$LOG"' EXIT
# Re-import so new class_name scripts are registered.
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true
set +e
"$GODOT" --headless --path . --script res://tests/run_tests.gd -- "${1:-}" 2>&1 | tee "$LOG"
status=${PIPESTATUS[0]}
set -e
if grep -qE '^(SCRIPT ERROR|ERROR):' "$LOG"; then
  echo "TESTS FAILED: Godot reported errors (see SCRIPT ERROR / ERROR lines above)"
  exit 1
fi
if [ "$status" -ne 0 ]; then
  echo "TESTS FAILED: exit code $status"
  exit "$status"
fi
echo "ALL TESTS PASSED"
