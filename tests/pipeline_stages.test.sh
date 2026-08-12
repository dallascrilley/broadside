#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)"
TMP_DIR="$(mktemp -d)"
BIN_DIR="$TMP_DIR/bin"
TMUX_LOG="$TMP_DIR/tmux.log"
RECIPE_DIR="$TMP_DIR/home/.config/broadside/recipes"
PROJECT_DIR="$TMP_DIR/project"

mkdir -p "$BIN_DIR" "$RECIPE_DIR" "$PROJECT_DIR/app"

cat > "$BIN_DIR/tmux" <<TMUX
#!/bin/bash
echo "tmux \$*" >> "$TMUX_LOG"
case "\$1" in
  has-session)
    exit 0
    ;;
  list-panes)
    if [[ "\$*" == *"#{pane_id}|#{pane_current_path}"* ]]; then
      echo "%1|$PROJECT_DIR/app"
      echo "%2|$PROJECT_DIR/app"
    elif [[ "\$*" == *"#{pane_id}"* ]]; then
      echo "%1"
      echo "%2"
    else
      echo "%1"
      echo "%2"
    fi
    ;;
  display-message)
    if [[ "\$*" == *"#{pane_current_path}"* ]]; then
      echo "$PROJECT_DIR/app"
    else
      echo "123"
    fi
    ;;
  capture-pane)
    if [[ "\$*" == *"-t %1"* ]]; then
      echo "ERROR: failure in pane 1"
    else
      echo "OK: success in pane 2"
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
export PROJECT_DIR
mkdir -p "$HOME"

cat > "$RECIPE_DIR/pipeline.yaml" <<RECIPE
name: pipeline
description: ""
model: haiku
directory: $PROJECT_DIR
pattern: "*"
stages:
  - name: detect
    prompt: |
      scan
  - name: fix
    filter: failures
    prompt: |
      Fix based on:
      {{PREV_OUTPUT}}
RECIPE

# shellcheck source=../lib/common.sh
source "$ROOT_DIR/lib/common.sh"
# shellcheck source=../commands/recipe.sh
source "$ROOT_DIR/commands/recipe.sh"

recipe_run --yes --no-attach pipeline >/dev/null

if ! grep -q "Fix based on" "$TMUX_LOG"; then
  cat "$TMUX_LOG"
  echo "FAIL: missing stage 2 prompt"
  exit 1
fi
if ! grep -q "ERROR: failure in pane 1" "$TMUX_LOG"; then
  cat "$TMUX_LOG"
  echo "FAIL: missing prev output"
  exit 1
fi

rm -rf "$TMP_DIR"
