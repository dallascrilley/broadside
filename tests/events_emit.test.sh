#!/bin/bash
# Test: emit_event writes valid JSONL and respects --events-off

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)"
# shellcheck source=../lib/common.sh
source "${SCRIPT_DIR}/lib/common.sh"

ERRORS=0

# Use a temp dir for events
TMPDIR_EVENTS=$(mktemp -d)
WIZARD_EVENTS_FILE="$TMPDIR_EVENTS/events.jsonl"
CONFIG_DIR="$TMPDIR_EVENTS"

# Test 1: emit_event writes a JSONL line
emit_event "test.event" "key1=value1" "key2=value2"
if [[ ! -f "$WIZARD_EVENTS_FILE" ]]; then
  echo "FAIL: events file not created"
  ERRORS=$((ERRORS + 1))
else
  LINE_COUNT=$(wc -l < "$WIZARD_EVENTS_FILE" | tr -d ' ')
  if [[ "$LINE_COUNT" -ne 1 ]]; then
    echo "FAIL: expected 1 line, got $LINE_COUNT"
    ERRORS=$((ERRORS + 1))
  fi

  # Validate JSON structure (if jq available)
  if command -v jq &>/dev/null; then
    if ! jq -e '.timestamp and .type and .session and .data' "$WIZARD_EVENTS_FILE" >/dev/null 2>&1; then
      echo "FAIL: invalid JSON structure"
      ERRORS=$((ERRORS + 1))
    fi
    TYPE=$(jq -r '.type' "$WIZARD_EVENTS_FILE")
    if [[ "$TYPE" != "test.event" ]]; then
      echo "FAIL: expected type 'test.event', got '$TYPE'"
      ERRORS=$((ERRORS + 1))
    fi
    K1=$(jq -r '.data.key1' "$WIZARD_EVENTS_FILE")
    if [[ "$K1" != "value1" ]]; then
      echo "FAIL: expected data.key1='value1', got '$K1'"
      ERRORS=$((ERRORS + 1))
    fi
  fi
fi

# Test 2: --events-off suppresses events
rm -f "$WIZARD_EVENTS_FILE"
WIZARD_EVENTS_ENABLED=false
emit_event "suppressed.event" "x=1"
if [[ -f "$WIZARD_EVENTS_FILE" ]]; then
  echo "FAIL: events file created when events disabled"
  ERRORS=$((ERRORS + 1))
fi
WIZARD_EVENTS_ENABLED=true

# Test 3: multiple events append
rm -f "$WIZARD_EVENTS_FILE"
emit_event "first.event" "a=1"
emit_event "second.event" "b=2"
LINE_COUNT=$(wc -l < "$WIZARD_EVENTS_FILE" | tr -d ' ')
if [[ "$LINE_COUNT" -ne 2 ]]; then
  echo "FAIL: expected 2 lines after 2 events, got $LINE_COUNT"
  ERRORS=$((ERRORS + 1))
fi

# Cleanup
rm -rf "$TMPDIR_EVENTS"

if [[ $ERRORS -eq 0 ]]; then
  echo "PASS: all events tests passed"
  exit 0
else
  echo "FAIL: $ERRORS events test(s) failed"
  exit 1
fi
