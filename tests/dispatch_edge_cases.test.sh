#!/bin/bash
# Test: dispatch edge cases — JSON mode, missing file, pane count mismatch
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)"
TMP_DIR="$(mktemp -d)"
BIN_DIR="$TMP_DIR/bin"
TMUX_LOG="$TMP_DIR/tmux.log"

mkdir -p "$BIN_DIR" "$TMP_DIR/project-alpha" "$TMP_DIR/project-beta"

cat > "$BIN_DIR/tmux" <<'TMUX'
#!/bin/bash
echo "tmux $*" >> "$TMUX_LOG"
case "$1" in
  has-session) exit 0 ;;
  list-panes)
    if [[ "$*" == *"#{pane_id}|#{pane_current_path}"* ]]; then
      echo "%1|${PANE_DIR_ONE}"
      echo "%2|${PANE_DIR_TWO}"
    else
      echo "%1"
      echo "%2"
    fi
    ;;
  show-window-options) echo "on" ;;
  setw) exit 0 ;;
  send-keys) echo "tmux $*" >> "$TMUX_LOG"; exit 0 ;;
  *) exit 0 ;;
esac
TMUX
chmod +x "$BIN_DIR/tmux"

export PATH="$BIN_DIR:$PATH"
export TMUX_LOG
export PANE_DIR_ONE="$TMP_DIR/project-alpha"
export PANE_DIR_TWO="$TMP_DIR/project-beta"
export HOME="$TMP_DIR/home"
export BROADSIDE_SESSION="broadside-test"
export NO_COLOR=1
mkdir -p "$HOME"

# shellcheck source=../lib/common.sh
source "$ROOT_DIR/lib/common.sh"
# shellcheck source=../commands/dispatch.sh
source "$ROOT_DIR/commands/dispatch.sh"

ERRORS=0

# Test 1: JSON dispatch matches by basename
JSON_FILE="$TMP_DIR/tasks.json"
cat > "$JSON_FILE" <<'JSON'
{
  "project-alpha": "Fix all tests in alpha",
  "project-beta": "Add docs for beta"
}
JSON

> "$TMUX_LOG"
cmd_dispatch --json "$JSON_FILE" --skip-unmatched -y

if ! grep -q "send-keys -t %1" "$TMUX_LOG"; then
  echo "FAIL: JSON dispatch did not send to pane %1"
  ERRORS=$((ERRORS + 1))
fi
if ! grep -q "send-keys -t %2" "$TMUX_LOG"; then
  echo "FAIL: JSON dispatch did not send to pane %2"
  ERRORS=$((ERRORS + 1))
fi

# Test 2: Missing file errors (run in subshell since die calls exit)
if (cmd_dispatch --file "$TMP_DIR/nonexistent.txt" -y 2>/dev/null); then
  echo "FAIL: dispatch should fail for missing file"
  ERRORS=$((ERRORS + 1))
fi

# Test 3: Pane count mismatch without --skip-unmatched errors
MISMATCH_FILE="$TMP_DIR/mismatch.txt"
cat > "$MISMATCH_FILE" <<'PROMPTS'
Only one prompt
PROMPTS

if (cmd_dispatch --file "$MISMATCH_FILE" -y 2>/dev/null); then
  echo "FAIL: dispatch should fail on pane count mismatch without --skip-unmatched"
  ERRORS=$((ERRORS + 1))
fi

# Test 4: Cannot use both --file and --json
if (cmd_dispatch --file "$MISMATCH_FILE" --json "$JSON_FILE" -y 2>/dev/null); then
  echo "FAIL: dispatch should reject both --file and --json"
  ERRORS=$((ERRORS + 1))
fi

# Test 5: No input mode errors
if (cmd_dispatch -y 2>/dev/null); then
  echo "FAIL: dispatch should error without --file or --json"
  ERRORS=$((ERRORS + 1))
fi

rm -rf "$TMP_DIR"

if [[ $ERRORS -eq 0 ]]; then
  exit 0
else
  echo "FAIL: $ERRORS dispatch edge case test(s) failed"
  exit 1
fi
