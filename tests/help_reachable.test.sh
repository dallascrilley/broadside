#!/bin/bash
# `broadside <cmd> --help` is how a cold user finds out what to install, so it
# must print help and exit 0 for every command in `broadside --help`, even on a
# machine with no tmux, no jq and no AI CLI. Regression: `aggregate --help`
# exited 3 (Claude CLI not found) and `completion --help` exited 2 (Unknown
# shell), because dependency checks ran before the -h parser was reached.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)"
TMP_DIR="$(mktemp -d)"
EMPTY_BIN="$TMP_DIR/bin"
FAILED=0

# A PATH with none of broadside's dependencies on it, but with the coreutils
# broadside's own startup needs.
mkdir -p "$EMPTY_BIN"
for tool in basename dirname readlink cat sed grep sort uname date mktemp find printf tr wc mkdir; do
  src=$(command -v "$tool" 2>/dev/null) || continue
  ln -sf "$src" "$EMPTY_BIN/$tool"
done

# Commands are read from the entrypoint's own COMMANDS block, so a new command
# is covered the moment it is documented.
COMMANDS=$(sed -n '/^  launch /,/^$/p' "$ROOT_DIR/broadside" \
  | sed -E -n 's/^  ([a-z]+)([[:space:]]|<).*/\1/p')

if [[ -z "$COMMANDS" ]]; then
  echo "FAIL: could not parse command list out of $ROOT_DIR/broadside"
  exit 1
fi

count=0
for cmd in $COMMANDS; do
  count=$((count + 1))
  for flag in --help -h; do
    set +e
    out=$(PATH="$EMPTY_BIN" "$ROOT_DIR/broadside" "$cmd" "$flag" 2>&1)
    status=$?
    set -e

    if [[ $status -ne 0 ]]; then
      echo "FAIL: 'broadside $cmd $flag' exited $status (want 0)"
      echo "$out" | sed 's/^/    /' | head -5
      FAILED=1
    elif [[ -z "$out" ]]; then
      echo "FAIL: 'broadside $cmd $flag' printed nothing"
      FAILED=1
    fi
  done
done

# Sub-subcommand help must be reachable too.
for pair in "recipe run" "recipe list" "msg publish" "escalations list" "plan run" "test run"; do
  set +e
  out=$(PATH="$EMPTY_BIN" "$ROOT_DIR/broadside" $pair --help 2>&1)
  status=$?
  set -e
  if [[ $status -ne 0 ]]; then
    echo "FAIL: 'broadside $pair --help' exited $status (want 0)"
    echo "$out" | sed 's/^/    /' | head -5
    FAILED=1
  fi
done

if [[ $count -lt 15 ]]; then
  echo "FAIL: only parsed $count commands, expected the full command list"
  FAILED=1
fi

rm -rf "$TMP_DIR"

if [[ $FAILED -eq 0 ]]; then
  echo "PASS: --help exits 0 for all $count commands without dependencies"
  exit 0
fi
exit 1
