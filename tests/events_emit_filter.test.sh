#!/bin/bash
# Test: events command — type filtering, --tail, --clear, --json output
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)"
TMP_DIR="$(mktemp -d)"

export HOME="$TMP_DIR/home"
export NO_COLOR=1
mkdir -p "$HOME"

# shellcheck source=../lib/common.sh
source "$ROOT_DIR/lib/common.sh"
# shellcheck source=../commands/events.sh
source "$ROOT_DIR/commands/events.sh"

ERRORS=0

# Setup: write test events to JSONL
BROADSIDE_EVENTS_FILE="$TMP_DIR/events.jsonl"
CONFIG_DIR="$TMP_DIR"

cat > "$BROADSIDE_EVENTS_FILE" <<'EVENTS'
{"timestamp":"2026-01-15T10:00:00Z","type":"session.created","session":"broadside-test","data":{"dirs":3}}
{"timestamp":"2026-01-15T10:01:00Z","type":"broadcast.sent","session":"broadside-test","data":{"panes":3}}
{"timestamp":"2026-01-15T10:02:00Z","type":"broadcast.sent","session":"broadside-test","data":{"panes":3}}
{"timestamp":"2026-01-15T10:03:00Z","type":"capture.completed","session":"broadside-test","data":{"files":3}}
{"timestamp":"2026-01-15T10:04:00Z","type":"session.killed","session":"broadside-test","data":{}}
EVENTS

# Test 1: --type filter returns only matching events
OUTPUT=$(cmd_events --type "broadcast.sent" --json 2>/dev/null)
LINE_COUNT=$(echo "$OUTPUT" | grep -c "broadcast.sent" || true)
if [[ "$LINE_COUNT" -ne 2 ]]; then
  echo "FAIL: --type filter expected 2 broadcast.sent events, got $LINE_COUNT"
  ERRORS=$((ERRORS + 1))
fi

# Test 2: --tail limits output
OUTPUT=$(cmd_events --tail 2 --json 2>/dev/null)
LINE_COUNT=$(echo "$OUTPUT" | wc -l | tr -d ' ')
if [[ "$LINE_COUNT" -ne 2 ]]; then
  echo "FAIL: --tail 2 expected 2 lines, got $LINE_COUNT"
  ERRORS=$((ERRORS + 1))
fi

# Test 3: --json outputs raw JSONL
OUTPUT=$(cmd_events --tail 1 --json 2>/dev/null)
if ! echo "$OUTPUT" | grep -q '"type"'; then
  echo "FAIL: --json output should contain raw JSON"
  ERRORS=$((ERRORS + 1))
fi

# Test 4: --clear removes event log
cp "$BROADSIDE_EVENTS_FILE" "$TMP_DIR/events_backup.jsonl"
cmd_events --clear 2>/dev/null
if [[ -f "$BROADSIDE_EVENTS_FILE" ]]; then
  echo "FAIL: --clear should remove events file"
  ERRORS=$((ERRORS + 1))
fi

# Test 5: events on empty/missing file is not an error
OUTPUT=$(cmd_events --json 2>/dev/null)
# Should not error (exit code 0)

# Restore for more tests
cp "$TMP_DIR/events_backup.jsonl" "$BROADSIDE_EVENTS_FILE"

# Test 6: --type with no matches returns gracefully
OUTPUT=$(cmd_events --type "nonexistent.type" --json 2>/dev/null || true)
# Should not error

rm -rf "$TMP_DIR"

if [[ $ERRORS -eq 0 ]]; then
  exit 0
else
  echo "FAIL: $ERRORS events filter test(s) failed"
  exit 1
fi
