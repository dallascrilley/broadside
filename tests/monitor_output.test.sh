#!/bin/bash
# Test: monitor — helper functions (truncate, get_last_output, render_dashboard)
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)"
TMP_DIR="$(mktemp -d)"
BIN_DIR="$TMP_DIR/bin"

mkdir -p "$BIN_DIR"

# Mock tmux for monitor helpers
cat > "$BIN_DIR/tmux" <<'TMUX'
#!/bin/bash
case "$1" in
  has-session) exit 0 ;;
  list-panes)
    echo "0|%1|$PANE_DIR_ONE"
    echo "1|%2|$PANE_DIR_TWO"
    ;;
  capture-pane)
    echo "some output line"
    echo "another line"
    echo "> "
    ;;
  display-message)
    echo "12345"
    ;;
  *)
    exit 0
    ;;
esac
TMUX
chmod +x "$BIN_DIR/tmux"

# Mock tput
cat > "$BIN_DIR/tput" <<'TPUT'
#!/bin/bash
echo "120"
TPUT
chmod +x "$BIN_DIR/tput"

export PATH="$BIN_DIR:$PATH"
export HOME="$TMP_DIR/home"
export PANE_DIR_ONE="$TMP_DIR/app-one"
export PANE_DIR_TWO="$TMP_DIR/app-two"
export BROADSIDE_SESSION="broadside-test"
export NO_COLOR=1
mkdir -p "$HOME" "$PANE_DIR_ONE" "$PANE_DIR_TWO"

# shellcheck source=../lib/common.sh
source "$ROOT_DIR/lib/common.sh"
# shellcheck source=../commands/monitor.sh
source "$ROOT_DIR/commands/monitor.sh"

ERRORS=0

# Test 1: truncate function
RESULT=$(truncate "Hello World" 8)
if [[ "$RESULT" != "Hello..." ]]; then
  echo "FAIL: truncate('Hello World', 8) expected 'Hello...' got '$RESULT'"
  ERRORS=$((ERRORS + 1))
fi

# Test 2: truncate passes short strings through
RESULT=$(truncate "Hi" 10)
if [[ "$RESULT" != "Hi" ]]; then
  echo "FAIL: truncate('Hi', 10) expected 'Hi' got '$RESULT'"
  ERRORS=$((ERRORS + 1))
fi

# Test 3: truncate with exact length
RESULT=$(truncate "12345" 5)
if [[ "$RESULT" != "12345" ]]; then
  echo "FAIL: truncate('12345', 5) expected '12345' got '$RESULT'"
  ERRORS=$((ERRORS + 1))
fi

# Test 4: diff_line_class from report (monitor tests helper isolation)
# get_last_output returns something from the mock
RESULT=$(get_last_output "%1" "idle")
if [[ -z "$RESULT" ]]; then
  echo "FAIL: get_last_output returned empty"
  ERRORS=$((ERRORS + 1))
fi

rm -rf "$TMP_DIR"

if [[ $ERRORS -eq 0 ]]; then
  exit 0
else
  echo "FAIL: $ERRORS monitor output test(s) failed"
  exit 1
fi
