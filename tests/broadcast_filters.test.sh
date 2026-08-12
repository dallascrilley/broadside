#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)"
TMP_DIR="$(mktemp -d)"
BIN_DIR="$TMP_DIR/bin"
TMUX_LOG="$TMP_DIR/tmux.log"

mkdir -p "$BIN_DIR" "$TMP_DIR/api-one" "$TMP_DIR/web" "$TMP_DIR/api-two"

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
export PANE_DIR_ONE="$TMP_DIR/api-one"
export PANE_DIR_TWO="$TMP_DIR/web"
export PANE_DIR_THREE="$TMP_DIR/api-two"
export HOME="$TMP_DIR/home"
export BROADSIDE_SESSION="broadside-test"

mkdir -p "$HOME"

# shellcheck source=../lib/common.sh
source "$ROOT_DIR/lib/common.sh"
# shellcheck source=../commands/broadcast.sh
source "$ROOT_DIR/commands/broadcast.sh"

cmd_broadcast --only-dir "api*" --panes 1,3 -y "ping"

grep -q "send-keys -t %1" "$TMUX_LOG"
grep -q "send-keys -t %3" "$TMUX_LOG"
if grep -q "send-keys -t %2" "$TMUX_LOG"; then
  echo "FAIL: broadcast sent to filtered pane %2"
  exit 1
fi

rm -rf "$TMP_DIR"
