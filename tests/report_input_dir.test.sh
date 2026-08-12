#!/bin/bash
# `broadside report` needed a live tmux session and had no way to render a
# saved capture, while the README grouped it with commands that work without
# one. `report -i <capture-dir>` reads the repository list from the
# "# Directory:" headers written by `broadside capture`, so it works after the
# session is gone. Flag validation must also run before the session lookup, so
# a bad flag is exit 2 (usage) and never exit 4 (no session).
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)"
TMP_DIR="$(mktemp -d)"
BIN_DIR="$TMP_DIR/bin"
REPO_DIR="$TMP_DIR/repo-alpha"
CAPTURE_DIR="$TMP_DIR/capture"
FAILED=0

mkdir -p "$BIN_DIR" "$REPO_DIR" "$CAPTURE_DIR"

# No session anywhere.
cat > "$BIN_DIR/tmux" <<'TMUX'
#!/bin/bash
case "$1" in
  has-session) exit 1 ;;
  list-sessions) exit 1 ;;
  *) exit 0 ;;
esac
TMUX
chmod +x "$BIN_DIR/tmux"

jq_bin=$(command -v jq) && ln -sf "$jq_bin" "$BIN_DIR/jq"
git_bin=$(command -v git) && ln -sf "$git_bin" "$BIN_DIR/git"

export PATH="$BIN_DIR:/usr/bin:/bin"
export HOME="$TMP_DIR/home"
mkdir -p "$HOME"

# A repo with one committed file and one uncommitted edit.
git -C "$REPO_DIR" init -q
echo "original" > "$REPO_DIR/file.txt"
git -C "$REPO_DIR" add file.txt
git -C "$REPO_DIR" -c user.email=t@example.com -c user.name=Test commit -q -m init
echo "changed by an agent" > "$REPO_DIR/file.txt"

# What `broadside capture` writes.
cat > "$CAPTURE_DIR/repo-alpha.txt" <<CAPTURE
# Broadside Capture
# Directory: $REPO_DIR
# Captured: 2026-02-01T00:00:00+00:00
# Session: broadside-saved
#

done
CAPTURE

OUT_HTML="$TMP_DIR/report.html"

set +e
out=$("$ROOT_DIR/broadside" report -i "$CAPTURE_DIR" -o "$OUT_HTML" --no-open 2>&1)
status=$?
set -e

if [[ $status -ne 0 ]]; then
  echo "FAIL: report -i exited $status (want 0) with no live session"
  echo "$out" | sed 's/^/    /'
  FAILED=1
fi
if [[ ! -f "$OUT_HTML" ]]; then
  echo "FAIL: report -i wrote no HTML"
  FAILED=1
else
  if ! grep -q "repo-alpha" "$OUT_HTML"; then
    echo "FAIL: report -i did not include the captured repository"
    FAILED=1
  fi
  if ! grep -q "changed by an agent" "$OUT_HTML"; then
    echo "FAIL: report -i rendered no diff for the captured repository"
    FAILED=1
  fi
  if ! grep -q "broadside-saved" "$OUT_HTML"; then
    echo "FAIL: report -i did not carry the captured session name"
    FAILED=1
  fi
fi

# A capture directory with no broadside captures in it is a runtime error (1),
# not a silent empty report.
set +e
out=$("$ROOT_DIR/broadside" report -i "$TMP_DIR/nope" --no-open 2>&1)
status=$?
set -e
if [[ $status -ne 1 ]]; then
  echo "FAIL: report -i <missing dir> exited $status (want 1)"
  echo "$out" | sed 's/^/    /'
  FAILED=1
fi

# Without --input the live-session requirement still holds, and it is stated in
# the help text rather than left implicit.
set +e
out=$("$ROOT_DIR/broadside" report --no-open 2>&1)
status=$?
set -e
if [[ $status -ne 4 ]]; then
  echo "FAIL: report with no session and no --input exited $status (want 4)"
  echo "$out" | sed 's/^/    /'
  FAILED=1
fi

help_out=$("$ROOT_DIR/broadside" report --help 2>&1)
if ! grep -q -- "--input" <<<"$help_out"; then
  echo "FAIL: report --help does not document --input"
  FAILED=1
fi
if ! grep -q "exits 4 when no session is running" <<<"$help_out"; then
  echo "FAIL: report --help does not state the live-session requirement"
  FAILED=1
fi

# Unknown flags are usage errors even when no session exists.
set +e
out=$("$ROOT_DIR/broadside" report --definitely-not-a-flag 2>&1)
status=$?
set -e
if [[ $status -ne 2 ]]; then
  echo "FAIL: report with an unknown flag exited $status (want 2, not the session check)"
  echo "$out" | sed 's/^/    /'
  FAILED=1
fi

rm -rf "$TMP_DIR"

if [[ $FAILED -eq 0 ]]; then
  echo "PASS: report renders a saved capture without a session and validates flags first"
  exit 0
fi
exit 1
