#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)"
TMP_DIR="$(mktemp -d)"

export HOME="$TMP_DIR/home"
mkdir -p "$HOME"

# shellcheck source=../lib/common.sh
source "$ROOT_DIR/lib/common.sh"
# shellcheck source=../commands/metrics.sh
source "$ROOT_DIR/commands/metrics.sh"

metrics_record_session_start "broadside-test" 2
metrics_record_pane_idle "broadside-test" "%1" 5
metrics_record_pane_idle "broadside-test" "%2" 9
metrics_record_session_total "broadside-test" 12
metrics_record_capture_counts 1 1

for i in {1..11}; do
  metrics_record_recipe_run "recipe-$i" "2026-02-02T00:00:0${i}Z" "2026-02-02T00:00:1${i}Z" 10 "true"
done

JSON_OUTPUT="$(cmd_metrics --json)"
echo "$JSON_OUTPUT" | jq -e '.captures.success == 1 and .captures.failure == 1' >/dev/null

LINES="$(cmd_metrics --last 10 | grep -c 'recipe-' || true)"
if [[ "$LINES" -ne 10 ]]; then
  echo "FAIL: expected 10 recipe lines, got $LINES"
  exit 1
fi

rm -rf "$TMP_DIR"
