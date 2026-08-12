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

cat > "$BIN_DIR/claude" <<'CLAUDE'
#!/bin/bash
exit 0
CLAUDE
chmod +x "$BIN_DIR/claude"

export PATH="$BIN_DIR:$PATH"
export TMUX_LOG
export HOME="$TMP_DIR/home"
export BROADSIDE_RECIPES_DIR="$HOME/.config/broadside/recipes"
mkdir -p "$BROADSIDE_RECIPES_DIR"

cat > "$BROADSIDE_RECIPES_DIR/empty-model.yaml" <<'RECIPE'
name: empty-model
description: ""
model:
directory: .
pattern: ""
prompt: |
  hello
RECIPE

# shellcheck source=lib/common.sh
source "$ROOT_DIR/lib/common.sh"
# shellcheck source=commands/recipe.sh
source "$ROOT_DIR/commands/recipe.sh"

recipe_run --yes empty-model

if [[ ! -f "$TMUX_LOG" ]]; then
  exit 1
fi
if ! grep -q "new-session" "$TMUX_LOG"; then
  cat "$TMUX_LOG"
  exit 1
fi
if ! grep -q -- "--model haiku" "$TMUX_LOG"; then
  cat "$TMUX_LOG"
  exit 1
fi
