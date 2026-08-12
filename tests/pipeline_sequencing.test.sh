#!/bin/bash
# Test: pipeline step ordering, --on-error abort vs continue
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)"
TMP_DIR="$(mktemp -d)"
BIN_DIR="$TMP_DIR/bin"
BROADSIDE_LOG="$TMP_DIR/broadside.log"
WORK_DIR="$TMP_DIR/work"
SCRIPT_DIR_STUB="$TMP_DIR/stub"

mkdir -p "$BIN_DIR" "$WORK_DIR" "$SCRIPT_DIR_STUB"

# Broadside stub that logs command order
cat > "$SCRIPT_DIR_STUB/broadside" <<'BROADSIDE'
#!/bin/bash
set -euo pipefail
LOG_FILE="${BROADSIDE_LOG}"
CMD="$1"
shift || true
echo "$CMD" >> "$LOG_FILE"
case "$CMD" in
  launch)
    mkdir -p "$HOME/.config/broadside"
    echo '{"session":"broadside-test"}' > "$HOME/.config/broadside/current-session.json"
    ;;
  capture)
    mkdir -p ./broadside-output/2026-02-01-000000
    ;;
esac
exit 0
BROADSIDE
chmod +x "$SCRIPT_DIR_STUB/broadside"

cat > "$BIN_DIR/tmux" <<'TMUX'
#!/bin/bash
case "$1" in
  has-session) exit 0 ;;
  list-sessions) echo "broadside-test" ;;
  *) exit 0 ;;
esac
TMUX
chmod +x "$BIN_DIR/tmux"

export PATH="$BIN_DIR:$PATH"
export HOME="$TMP_DIR/home"
export BROADSIDE_LOG
export NO_COLOR=1
mkdir -p "$HOME"

# shellcheck source=../lib/common.sh
source "$ROOT_DIR/lib/common.sh"
# shellcheck source=../commands/pipeline.sh
source "$ROOT_DIR/commands/pipeline.sh"

SCRIPT_DIR="$SCRIPT_DIR_STUB"
ERRORS=0

# Test 1: Steps execute in correct order
> "$BROADSIDE_LOG"
cd "$WORK_DIR"
cmd_pipeline --prompt "hello" --keep-session 2>/dev/null

EXPECTED_ORDER="launch
broadcast
wait
capture"

ACTUAL_ORDER=$(cat "$BROADSIDE_LOG")
if [[ "$ACTUAL_ORDER" != "$EXPECTED_ORDER" ]]; then
  echo "FAIL: step order wrong. Expected: $EXPECTED_ORDER Got: $ACTUAL_ORDER"
  ERRORS=$((ERRORS + 1))
fi

# Test 2: --on-error continue doesn't abort pipeline when broadcast fails
cat > "$SCRIPT_DIR_STUB/broadside" <<'BROADSIDE_FAIL'
#!/bin/bash
set -euo pipefail
LOG_FILE="${BROADSIDE_LOG}"
CMD="$1"
shift || true
echo "$CMD" >> "$LOG_FILE"
case "$CMD" in
  launch)
    mkdir -p "$HOME/.config/broadside"
    echo '{"session":"broadside-test"}' > "$HOME/.config/broadside/current-session.json"
    ;;
  broadcast)
    exit 1
    ;;
  capture)
    mkdir -p ./broadside-output/2026-02-01-000000
    ;;
esac
exit 0
BROADSIDE_FAIL
chmod +x "$SCRIPT_DIR_STUB/broadside"

> "$BROADSIDE_LOG"
rm -rf "$WORK_DIR/broadside-output"
cd "$WORK_DIR"

# With --on-error continue, pipeline should keep going past broadcast failure
cmd_pipeline --prompt "hello" --on-error continue --keep-session 2>/dev/null || true

# wait and capture should still appear (pipeline continued)
if ! grep -q "wait" "$BROADSIDE_LOG"; then
  echo "FAIL: --on-error continue should continue past broadcast failure"
  ERRORS=$((ERRORS + 1))
fi

# Test 3: No prompt errors (subshell since die calls exit)
if (cmd_pipeline 2>/dev/null); then
  echo "FAIL: pipeline should fail without --prompt"
  ERRORS=$((ERRORS + 1))
fi

rm -rf "$TMP_DIR"

if [[ $ERRORS -eq 0 ]]; then
  exit 0
else
  echo "FAIL: $ERRORS pipeline sequencing test(s) failed"
  exit 1
fi
