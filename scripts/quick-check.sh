#!/usr/bin/env bash
# PostToolUse hook: format + fast unit tests for the area touched by an Edit/Write.
# Hook input/exit-code contract: https://code.claude.com/docs/en/hooks
# Exit code 2 feeds stderr back to Claude so it fixes the failure.
# Can also run by hand: scripts/quick-check.sh <path>
set -uo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
if [[ $# -ge 1 ]]; then
  file="$1"
else
  file=$(python3 -c 'import json,sys; print(json.load(sys.stdin).get("tool_input",{}).get("file_path",""))' 2>/dev/null || true)
fi
rel="${file#"$root"/}"
log=$(mktemp)
status=0
case "$rel" in
  core/*)
    if command -v clang-format >/dev/null && [[ "$rel" =~ \.(cpp|h|hpp)$ ]]; then clang-format -i "$root/$rel"; fi
    make -C "$root" core-test >"$log" 2>&1 || status=$?
    ;;
  core-rs/*)
    (cd "$root/core-rs" && cargo fmt --all && cargo test --quiet) >"$log" 2>&1 || status=$?
    ;;
  apps/*)
    make -C "$root" swift-test >"$log" 2>&1 || status=$?
    ;;
  *)
    exit 0
    ;;
esac
if [[ $status -ne 0 ]]; then
  echo "quick-check failed for $rel:" >&2
  tail -40 "$log" >&2
  rm -f "$log"
  exit 2
fi
rm -f "$log"
exit 0
