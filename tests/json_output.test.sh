#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)"
TMP_DIR="$(mktemp -d)"
BIN_DIR="$TMP_DIR/bin"

mkdir -p "$BIN_DIR"

# shellcheck source=lib/common.sh
source "$ROOT_DIR/lib/common.sh"

ERRORS=0

OUTPUT=$'Line one\nHe said "hello"\twith tab\rand backslash \\\\ ok'
DIR_PATH="$TMP_DIR/dir with spaces"
STATUS="success"

ORIG_PATH="$PATH"
PATH="$BIN_DIR"
JSON_OUTPUT=$(build_json_object "$DIR_PATH" "$STATUS" "$OUTPUT")
PATH="$ORIG_PATH"

PARSED_OUTPUT=$(
  JSON_INPUT="$JSON_OUTPUT" /usr/bin/python3 - <<'PY'
import json
import os
import sys

obj = json.loads(os.environ["JSON_INPUT"])
sys.stdout.write(obj["output"])
PY
)

PARSED_DIR=$(
  JSON_INPUT="$JSON_OUTPUT" /usr/bin/python3 - <<'PY'
import json
import os
import sys

obj = json.loads(os.environ["JSON_INPUT"])
sys.stdout.write(obj["dir"])
PY
)

PARSED_STATUS=$(
  JSON_INPUT="$JSON_OUTPUT" /usr/bin/python3 - <<'PY'
import json
import os
import sys

obj = json.loads(os.environ["JSON_INPUT"])
sys.stdout.write(obj["status"])
PY
)

if [[ "$PARSED_OUTPUT" != "$OUTPUT" ]]; then
  echo "FAIL: output mismatch"
  ERRORS=$((ERRORS + 1))
fi

if [[ "$PARSED_DIR" != "$DIR_PATH" ]]; then
  echo "FAIL: dir mismatch"
  ERRORS=$((ERRORS + 1))
fi

if [[ "$PARSED_STATUS" != "$STATUS" ]]; then
  echo "FAIL: status mismatch"
  ERRORS=$((ERRORS + 1))
fi

rm -rf "$TMP_DIR"

if [[ $ERRORS -eq 0 ]]; then
  exit 0
else
  echo "FAIL: $ERRORS json_output test(s) failed"
  exit 1
fi
