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
    echo "%2"
    echo "%3"
    ;;
  show-window-options)
    echo "on"
    ;;
  setw)
    exit 0
    ;;
  send-keys)
    exit 0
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
mkdir -p "$HOME"

# shellcheck source=../lib/common.sh
source "$ROOT_DIR/lib/common.sh"
# shellcheck source=../commands/inject.sh
source "$ROOT_DIR/commands/inject.sh"

cmd_inject --pane 2 --text "Use pattern X"

if ! grep -q "send-keys -t %2" "$TMUX_LOG"; then
  echo "FAIL: expected inject to send to pane 2"
  exit 1
fi

cmd_inject --all --text "Broadcast context"

grep -q "send-keys -t %1" "$TMUX_LOG"
grep -q "send-keys -t %2" "$TMUX_LOG"
grep -q "send-keys -t %3" "$TMUX_LOG"

rm -rf "$TMP_DIR"
