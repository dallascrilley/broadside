#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)"
TMP_DIR="$(mktemp -d)"
BIN_DIR="$TMP_DIR/bin"
TMUX_LOG="$TMP_DIR/tmux.log"
CHANGED_LOG="$TMP_DIR/changed.log"

mkdir -p "$BIN_DIR"

cat > "$BIN_DIR/tmux" <<'TMUX'
#!/bin/bash
echo "tmux $*" >> "$TMUX_LOG"
exit 0
TMUX
chmod +x "$BIN_DIR/tmux"

export PATH="$BIN_DIR:$PATH"
export TMUX_LOG
export HOME="$TMP_DIR/home"

mkdir -p "$HOME"

# shellcheck source=../lib/common.sh
source "$ROOT_DIR/lib/common.sh"
# shellcheck source=../commands/launch.sh
source "$ROOT_DIR/commands/launch.sh"

get_changed_dirs_branch() {
  echo "$1|$2|$3" > "$CHANGED_LOG"
  printf '%s\n' "$1/app-one"
}

BASE_DIR="$TMP_DIR/projects"
mkdir -p "$BASE_DIR/app-one"

cmd_launch --changed "$BASE_DIR" --panes-only --no-attach

if ! grep -q "${BASE_DIR}|main|1" "$CHANGED_LOG"; then
  echo "FAIL: --changed consumed target dir or wrong base"
  exit 1
fi

rm -rf "$TMP_DIR"
