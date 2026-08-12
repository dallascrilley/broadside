#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)"
TMP_DIR="$(mktemp -d)"
BIN_DIR="$TMP_DIR/bin"
TMUX_LOG="$TMP_DIR/tmux.log"
RECIPE_DIR="$TMP_DIR/home/.config/broadside/recipes"
PROJECT_DIR="$TMP_DIR/project"

mkdir -p "$BIN_DIR" "$RECIPE_DIR" "$PROJECT_DIR/app"

cat > "$BIN_DIR/tmux" <<'TMUX'
#!/bin/bash
echo "tmux $*" >> "$TMUX_LOG"
case "$1" in
  has-session)
    exit 0
    ;;
  list-panes)
    if [[ "$*" == *"#{pane_id}"* ]]; then
      echo "%1"
      echo "%2"
    else
      echo "%1"
      echo "%2"
    fi
    ;;
  display-message)
    if [[ "$*" == *"#{pane_current_path}"* ]]; then
      echo "/tmp/project"
    else
      echo "123"
    fi
    ;;
  show-window-options)
    echo "on"
    ;;
  setw|split-window|select-layout|new-session|kill-session|send-keys)
    exit 0
    ;;
  *)
    exit 0
    ;;
esac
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
export BROADSIDE_RECIPES_DIR="$RECIPE_DIR"
mkdir -p "$HOME"

cat > "$RECIPE_DIR/alpha.yaml" <<RECIPE
name: alpha
description: ""
model: haiku
directory: $PROJECT_DIR
pattern: "*"
prompt: |
  do alpha
RECIPE

cat > "$RECIPE_DIR/bravo.yaml" <<RECIPE
name: bravo
description: ""
model: haiku
directory: $PROJECT_DIR
pattern: "*"
prompt: |
  do bravo
RECIPE

# shellcheck source=../lib/common.sh
source "$ROOT_DIR/lib/common.sh"
# shellcheck source=../commands/recipe.sh
source "$ROOT_DIR/commands/recipe.sh"

recipe_compose --yes alpha bravo --name composed >/dev/null

if [[ ! -f "$RECIPE_DIR/composed.yaml" ]]; then
  echo "FAIL: composed recipe not written"
  exit 1
fi

grep -q "do alpha" "$TMUX_LOG"
grep -q "do bravo" "$TMUX_LOG"

rm -rf "$TMP_DIR"
