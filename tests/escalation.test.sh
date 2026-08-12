#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)"
TMP_DIR="$(mktemp -d)"
BIN_DIR="$TMP_DIR/bin"
TMUX_LOG="$TMP_DIR/tmux.log"

mkdir -p "$BIN_DIR"

cat > "$BIN_DIR/tmux" <<'TMUX'
#!/bin/bash
echo "tmux $*" >> "$TMUX_LOG"
case "$1" in
  has-session)
    exit 0
    ;;
  list-panes)
    echo "%1"
    ;;
  display-message)
    if [[ "$*" == *"#{pane_current_path}"* ]]; then
      echo "/tmp/project"
    else
      echo "123"
    fi
    ;;
  capture-pane)
    echo "running tests"
    echo "ERROR: boom"
    echo "still running"
    ;;
  *)
    exit 0
    ;;
esac
TMUX
chmod +x "$BIN_DIR/tmux"

export PATH="$BIN_DIR:$PATH"
export TMUX_LOG
export HOME="$TMP_DIR/home"
export BROADSIDE_SESSION="broadside-test"
export BROADSIDE_ERROR_PATTERNS="ERROR"
mkdir -p "$HOME"

# shellcheck source=../lib/common.sh
source "$ROOT_DIR/lib/common.sh"
# shellcheck source=../commands/wait.sh
source "$ROOT_DIR/commands/wait.sh"
# shellcheck source=../commands/escalations.sh
source "$ROOT_DIR/commands/escalations.sh"

cmd_wait --timeout 1 --poll 1 >/dev/null 2>&1 || true

ESC_DIR="$HOME/.config/broadside/escalations"
if [[ ! -d "$ESC_DIR" ]]; then
  echo "FAIL: escalations dir missing"
  exit 1
fi

COUNT=$(ls "$ESC_DIR" | wc -l | tr -d ' ')
if [[ "$COUNT" -lt 1 ]]; then
  echo "FAIL: escalation file not created"
  exit 1
fi

LIST_OUTPUT=$(cmd_escalations list --last 5)
echo "$LIST_OUTPUT" | grep -q "broadside-test"

rm -rf "$TMP_DIR"
