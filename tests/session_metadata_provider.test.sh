#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null && pwd)"
TMP_DIR="$(mktemp -d)"
BIN_DIR="$TMP_DIR/bin"
TMUX_LOG="$TMP_DIR/tmux.log"

mkdir -p "$BIN_DIR"

cat > "$BIN_DIR/tmux" <<'TMUX'
#!/bin/bash
echo "tmux $*" >> "$TMUX_LOG"
exit 0
TMUX
chmod +x "$BIN_DIR/tmux"

cat > "$BIN_DIR/gemini" <<'GEMINI'
#!/bin/bash
exit 0
GEMINI
chmod +x "$BIN_DIR/gemini"

export PATH="$BIN_DIR:$PATH"
export TMUX_LOG
export HOME="$TMP_DIR/home"
mkdir -p "$HOME"

# shellcheck source=lib/common.sh
source "$ROOT_DIR/lib/common.sh"
# shellcheck source=commands/launch.sh
source "$ROOT_DIR/commands/launch.sh"

BASE_DIR="$TMP_DIR/projects"
mkdir -p "$BASE_DIR/app-two"

cmd_launch "$BASE_DIR" --gemini --model gemini-1.5-pro --no-attach

jq -e '.provider == "gemini"' "$HOME/.config/tmux-wizard/current-session.json" >/dev/null
