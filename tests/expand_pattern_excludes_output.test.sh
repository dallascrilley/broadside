#!/bin/bash
# `broadside capture` writes ./broadside-output/<ts> into the launch root, so a
# later `broadside launch` in that same directory used to spawn an agent pane
# for the capture artifacts. Directory enumeration must skip broadside's own
# output directories.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)"
TMP_DIR="$(mktemp -d)"
BASE_DIR="$TMP_DIR/projects"
FAILED=0

mkdir -p "$BASE_DIR/api" "$BASE_DIR/web" "$BASE_DIR/broadside-output/20260201-000000" "$BASE_DIR/.hidden"

# shellcheck source=../lib/common.sh
source "$ROOT_DIR/lib/common.sh"

assert_dirs() {
  local label=$1 pattern=$2 expected=$3 got
  got=$(expand_pattern "$BASE_DIR" "$pattern" | sed "s|^$BASE_DIR/||" | tr '\n' ' ' | sed 's/ *$//')
  if [[ "$got" != "$expected" ]]; then
    echo "FAIL: $label = '$got', want '$expected'"
    FAILED=1
  fi
}

assert_dirs "default pattern" "*" "api web"
assert_dirs "empty pattern" "" "api web"

# An explicit glob must not smuggle the output dir back in either.
assert_dirs "explicit glob" "broadside-output" ""

# The exclusion list is overridable for anyone who really does want it.
BROADSIDE_EXCLUDE_DIRS="api"
assert_dirs "override" "*" "broadside-output web"
unset BROADSIDE_EXCLUDE_DIRS

rm -rf "$TMP_DIR"

if [[ $FAILED -eq 0 ]]; then
  echo "PASS: expand_pattern excludes broadside-output"
  exit 0
fi
exit 1
