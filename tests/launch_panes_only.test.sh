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

# Provider stubs (should not be required in panes-only mode)
cat > "$BIN_DIR/gemini" <<'GEMINI'
#!/bin/bash
exit 0
GEMINI
chmod +x "$BIN_DIR/gemini"

cat > "$BIN_DIR/claude" <<'CLAUDE'
#!/bin/bash
exit 0
CLAUDE
chmod +x "$BIN_DIR/claude"

export PATH="$BIN_DIR:$PATH"
export TMUX_LOG
export HOME="$TMP_DIR/home"
mkdir -p "$HOME"

# shellcheck source=lib/common.sh
source "$ROOT_DIR/lib/common.sh"
# shellcheck source=commands/launch.sh
source "$ROOT_DIR/commands/launch.sh"

BASE_DIR="$TMP_DIR/projects"
mkdir -p "$BASE_DIR/app-one" "$BASE_DIR/app-two"

# Panes-only should not require --model even if a provider flag is present.
cmd_launch "$BASE_DIR" --panes-only --gemini --no-attach

jq -e '.provider == "shell"' "$HOME/.config/tmux-wizard/current-session.json" >/dev/null
jq -e '.model == ""' "$HOME/.config/tmux-wizard/current-session.json" >/dev/null

grep -q "new-session" "$TMUX_LOG"
grep -q "split-window" "$TMUX_LOG"
if grep -q -- "claude " "$TMUX_LOG"; then
  exit 1
fi
if grep -q -- "gemini " "$TMUX_LOG"; then
  exit 1
fi
