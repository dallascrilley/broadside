#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null && pwd)"
TMP_DIR="$(mktemp -d)"
BIN_DIR="$TMP_DIR/bin"
TMUX_LOG="$TMP_DIR/tmux.log"

mkdir -p "$BIN_DIR"

# Stub tmux
cat > "$BIN_DIR/tmux" <<'TMUX'
#!/bin/bash
echo "tmux $*" >> "$TMUX_LOG"
exit 0
TMUX
chmod +x "$BIN_DIR/tmux"

# Stub claude
cat > "$BIN_DIR/claude" <<'STUB'
#!/bin/bash
exit 0
STUB
chmod +x "$BIN_DIR/claude"

# Stub gum: always selects app-two
cat > "$BIN_DIR/gum" <<'GUM'
#!/bin/bash
# Read stdin lines, output only app-two
grep -m1 '^app-two$'
GUM
chmod +x "$BIN_DIR/gum"

export PATH="$BIN_DIR:$PATH"
export TMUX_LOG
export HOME="$TMP_DIR/home"
mkdir -p "$HOME"

# shellcheck source=lib/common.sh
source "$ROOT_DIR/lib/common.sh"
# shellcheck source=commands/launch.sh
source "$ROOT_DIR/commands/launch.sh"

BASE_DIR="$TMP_DIR/projects"
mkdir -p "$BASE_DIR/app-one" "$BASE_DIR/app-two" "$BASE_DIR/app-three"

# --- Test 1: Interactive mode selects only app-two ---
cmd_launch "$BASE_DIR" --interactive --no-attach

# Verify session metadata has only 1 directory
pane_count=$(jq '.directories | length' "$HOME/.config/tmux-wizard/current-session.json")
if [[ "$pane_count" -ne 1 ]]; then
  echo "FAIL: expected 1 pane, got $pane_count"
  exit 1
fi

# Verify the selected dir is app-two
selected_dir=$(jq -r '.directories[0]' "$HOME/.config/tmux-wizard/current-session.json")
if [[ "$selected_dir" != *"app-two"* ]]; then
  echo "FAIL: expected app-two in pane dir, got $selected_dir"
  exit 1
fi

echo "PASS: interactive mode selected correct subset"

# --- Test 2: Interactive mode with no selection dies ---
rm -f "$TMUX_LOG" "$HOME/.config/tmux-wizard/current-session.json"

# Replace gum stub with one that outputs nothing (user pressed Enter without selecting)
cat > "$BIN_DIR/gum" <<'GUM_EMPTY'
#!/bin/bash
exit 0
GUM_EMPTY
chmod +x "$BIN_DIR/gum"

if (cmd_launch "$BASE_DIR" --interactive --no-attach 2>/dev/null); then
  echo "FAIL: expected error when no directories selected"
  exit 1
fi

echo "PASS: interactive mode dies on empty selection"

# --- Test 3: Missing gum and fzf dies with helpful message ---
rm -f "$BIN_DIR/gum" "$BIN_DIR/fzf"

ORIG_PATH="$PATH"
PATH="$BIN_DIR:/usr/bin:/bin"
if output=$( (cmd_launch "$BASE_DIR" --interactive --no-attach) 2>&1 ); then
  echo "FAIL: expected error when gum/fzf missing"
  PATH="$ORIG_PATH"
  exit 1
fi
PATH="$ORIG_PATH"

if [[ "$output" != *"gum"* ]] || [[ "$output" != *"fzf"* ]]; then
  echo "FAIL: error message should mention gum and fzf, got: $output"
  exit 1
fi

echo "PASS: missing TUI tool gives helpful error"

# --- Test 4: Duplicate basenames are disambiguated in tui_select_dirs ---

# Create dirs with same basename under different parents
DUP_DIR="$TMP_DIR/dup-project"
mkdir -p "$DUP_DIR/apps/api" "$DUP_DIR/services/api" "$DUP_DIR/unique-web"

# Stub gum: select the label containing "services/api"
cat > "$BIN_DIR/gum" <<'GUM_DUP'
#!/bin/bash
# With duplicates, labels become parent/basename — select services/api
grep -m1 'services/api'
GUM_DUP
chmod +x "$BIN_DIR/gum"

# Call tui_select_dirs directly with paths that have duplicate basenames
result=$(tui_select_dirs "$DUP_DIR/apps/api" "$DUP_DIR/services/api" "$DUP_DIR/unique-web")

if [[ "$result" != "$DUP_DIR/services/api" ]]; then
  echo "FAIL: expected $DUP_DIR/services/api, got: $result"
  exit 1
fi

echo "PASS: duplicate basenames disambiguated in interactive picker"

rm -rf "$TMP_DIR"
