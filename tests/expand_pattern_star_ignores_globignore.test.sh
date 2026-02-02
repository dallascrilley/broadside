#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)"
TMP_DIR="$(mktemp -d)"
BASE_DIR="$TMP_DIR/projects"

mkdir -p "$BASE_DIR/issue-20" "$BASE_DIR/issue-21" "$BASE_DIR/issue-22"

GLOBIGNORE="issue-22"

# shellcheck source=lib/common.sh
source "$ROOT_DIR/lib/common.sh"

result=$(expand_pattern "$BASE_DIR" "*")
count=$(printf '%s\n' "$result" | wc -l | tr -d ' ')

if [[ "$count" -ne 3 ]]; then
  echo "FAIL: expected 3 dirs, got $count"
  printf '%s\n' "$result"
  exit 1
fi

if ! printf '%s\n' "$result" | grep -q "issue-22"; then
  echo "FAIL: issue-22 missing from expand_pattern output"
  printf '%s\n' "$result"
  exit 1
fi

unset GLOBIGNORE
rm -rf "$TMP_DIR"

echo "PASS: expand_pattern '*' ignores GLOBIGNORE"
