#!/bin/bash
# `broadside --dry-run pipeline --prompt X` must preview the chain and exit 0.
# It used to exit 1 with no output at all (errexit killed the script on the
# unguarded `session=$(get_broadside_session)`), and with a session present it
# targeted that session and really ran `wait`, blocking for the full timeout.
#
# A decoy session is live for the whole test: nothing here may send keys to it,
# capture from it, attach to it, or kill it.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)"
TMP_DIR="$(mktemp -d)"
BIN_DIR="$TMP_DIR/bin"
TMUX_LOG="$TMP_DIR/tmux.log"
PROJECT_DIR="$TMP_DIR/project"
OUT_FILE="$TMP_DIR/out.txt"
FAILED=0

mkdir -p "$BIN_DIR" "$PROJECT_DIR/app-one" "$PROJECT_DIR/app-two"

cat > "$BIN_DIR/tmux" <<TMUX
#!/bin/bash
echo "tmux \$*" >> "$TMUX_LOG"
case "\$1" in
  has-session) exit 0 ;;
  list-sessions) echo "broadside-decoy" ;;
  list-panes) echo "%1|$PROJECT_DIR/app-one" ;;
  display-message) echo "123" ;;
  capture-pane) echo "still working" ;;
  *) exit 0 ;;
esac
TMUX
chmod +x "$BIN_DIR/tmux"

jq_bin=$(command -v jq) && ln -sf "$jq_bin" "$BIN_DIR/jq"

export PATH="$BIN_DIR:/usr/bin:/bin"
export HOME="$TMP_DIR/home"
mkdir -p "$HOME"

# Run with a watchdog: a dry run that reaches the real `wait` step would block
# for the full --timeout, so "finished quickly" is part of what is asserted.
run_bounded() {
  local secs=$1
  shift
  "$@" > "$OUT_FILE" 2>&1 &
  local pid=$!
  local waited=0
  while kill -0 "$pid" 2>/dev/null && [[ $waited -lt $secs ]]; do
    sleep 1
    waited=$((waited + 1))
  done
  if kill -0 "$pid" 2>/dev/null; then
    kill -9 "$pid" 2>/dev/null || true
    return 124
  fi
  local rc=0
  wait "$pid" || rc=$?
  return "$rc"
}

cd "$PROJECT_DIR"

set +e
run_bounded 30 "$ROOT_DIR/broadside" --dry-run pipeline --prompt "test prompt"
status=$?
set -e
out=$(cat "$OUT_FILE")

if [[ $status -eq 124 ]]; then
  echo "FAIL: dry-run pipeline blocked (it reached the real wait step)"
  FAILED=1
elif [[ $status -ne 0 ]]; then
  echo "FAIL: dry-run pipeline exited $status (want 0)"
  echo "$out" | sed 's/^/    /'
  FAILED=1
fi

if [[ -z "$out" ]]; then
  echo "FAIL: dry-run pipeline printed nothing"
  FAILED=1
fi
if ! grep -q "Would create session" <<<"$out"; then
  echo "FAIL: dry-run pipeline printed no launch preview"
  echo "$out" | sed 's/^/    /'
  FAILED=1
fi
if ! grep -q "Would broadcast" <<<"$out" || ! grep -q "test prompt" <<<"$out"; then
  echo "FAIL: dry-run pipeline did not preview the broadcast and its prompt"
  echo "$out" | sed 's/^/    /'
  FAILED=1
fi
if ! grep -q "Would wait up to 300s" <<<"$out"; then
  echo "FAIL: dry-run pipeline did not preview the wait step"
  echo "$out" | sed 's/^/    /'
  FAILED=1
fi
if ! grep -q "Would capture pane output" <<<"$out"; then
  echo "FAIL: dry-run pipeline did not preview the capture step"
  echo "$out" | sed 's/^/    /'
  FAILED=1
fi
if ! grep -q "Preview only" <<<"$out"; then
  echo "FAIL: dry-run pipeline printed no preview-only warning"
  echo "$out" | sed 's/^/    /'
  FAILED=1
fi

for verb in send-keys attach new-session kill-session split-window capture-pane; do
  if grep -q "^tmux $verb" "$TMUX_LOG"; then
    echo "FAIL: dry-run pipeline ran 'tmux $verb' against the pre-existing session"
    sed 's/^/    /' "$TMUX_LOG"
    FAILED=1
  fi
done

if [[ -d "$PROJECT_DIR/broadside-output" ]]; then
  echo "FAIL: dry-run pipeline created capture output"
  FAILED=1
fi

cd /
rm -rf "$TMP_DIR"

if [[ $FAILED -eq 0 ]]; then
  echo "PASS: dry-run pipeline previews every stage, exits 0, and touches no session"
  exit 0
fi
exit 1
