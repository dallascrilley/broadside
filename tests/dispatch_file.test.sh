#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)"
TMP_DIR="$(mktemp -d)"
BIN_DIR="$TMP_DIR/bin"
TMUX_LOG="$TMP_DIR/tmux.log"
PROMPTS_FILE="$TMP_DIR/prompts.txt"

mkdir -p "$BIN_DIR" "$TMP_DIR/app-one" "$TMP_DIR/app-two" "$TMP_DIR/app-three"

cat > "$BIN_DIR/tmux" <<'TMUX'
#!/bin/bash
echo "tmux $*" >> "$TMUX_LOG"
case "$1" in
  has-session)
    exit 0
    ;;
  list-panes)
    if [[ "$*" == *"#{pane_id}|#{pane_current_path}"* ]]; then
      echo "%1|${PANE_DIR_ONE}"
      echo "%2|${PANE_DIR_TWO}"
      echo "%3|${PANE_DIR_THREE}"
    else
      echo "%1"
      echo "%2"
      echo "%3"
    fi
    ;;
  show-window-options)
    echo "on"
    ;;
  setw)
    exit 0
    ;;
  send-keys)
    echo "tmux $*" >> "$TMUX_LOG"
    ;;
  *)
    exit 0
    ;;
esac
TMUX
chmod +x "$BIN_DIR/tmux"

export PATH="$BIN_DIR:$PATH"
export TMUX_LOG
export PANE_DIR_ONE="$TMP_DIR/app-one"
export PANE_DIR_TWO="$TMP_DIR/app-two"
export PANE_DIR_THREE="$TMP_DIR/app-three"
export HOME="$TMP_DIR/home"
export BROADSIDE_SESSION="broadside-test"

mkdir -p "$HOME"

cat > "$PROMPTS_FILE" <<'PROMPTS'
First prompt
Second prompt
PROMPTS

# shellcheck source=../lib/common.sh
source "$ROOT_DIR/lib/common.sh"
# shellcheck source=../commands/dispatch.sh
source "$ROOT_DIR/commands/dispatch.sh"

cmd_dispatch --file "$PROMPTS_FILE" --skip-unmatched -y

grep -q "send-keys -t %1" "$TMUX_LOG"
grep -q "send-keys -t %2" "$TMUX_LOG"
if grep -q "send-keys -t %3" "$TMUX_LOG"; then
  echo "FAIL: dispatch sent to unmatched pane %3"
  exit 1
fi

rm -rf "$TMP_DIR"
