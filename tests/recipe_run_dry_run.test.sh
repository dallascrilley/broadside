#!/bin/bash
# `broadside --dry-run recipe run <recipe>` must preview the whole recipe and
# execute nothing. It used to preview the launch step and then die at the
# broadcast step ("No tmux session found", exit 4) because the preview
# deliberately created no session - or, worse, broadcast into and attached to
# whatever session happened to already exist.
#
# A decoy session is live for the whole test: nothing here may send keys to it,
# attach to it, or kill it.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)"
TMP_DIR="$(mktemp -d)"
BIN_DIR="$TMP_DIR/bin"
TMUX_LOG="$TMP_DIR/tmux.log"
RECIPE_DIR="$TMP_DIR/home/.config/broadside/recipes"
PROJECT_DIR="$TMP_DIR/project"
FAILED=0

mkdir -p "$BIN_DIR" "$RECIPE_DIR" "$PROJECT_DIR/app-one" "$PROJECT_DIR/app-two"

# A tmux that always reports a live decoy session and logs every invocation.
cat > "$BIN_DIR/tmux" <<TMUX
#!/bin/bash
echo "tmux \$*" >> "$TMUX_LOG"
case "\$1" in
  has-session) exit 0 ;;
  list-sessions) echo "broadside-decoy" ;;
  list-panes) echo "%1|$PROJECT_DIR/app-one" ;;
  display-message) echo "123" ;;
  capture-pane) echo "> " ;;
  *) exit 0 ;;
esac
TMUX
chmod +x "$BIN_DIR/tmux"

jq_bin=$(command -v jq) && ln -sf "$jq_bin" "$BIN_DIR/jq"

# tmux and jq are present; no AI CLI is.
export PATH="$BIN_DIR:/usr/bin:/bin"
export HOME="$TMP_DIR/home"
export BROADSIDE_RECIPES_DIR="$RECIPE_DIR"
mkdir -p "$HOME"

# A built-in recipe, installed the way install.sh installs it.
cp "$ROOT_DIR/recipes/git-status.yaml" "$RECIPE_DIR/git-status.yaml"

# A staged recipe takes a different code path (recipe_run_stages).
cat > "$RECIPE_DIR/staged.yaml" <<RECIPE
name: staged
description: ""
model: haiku
directory: $PROJECT_DIR
pattern: "*"
stages:
  - name: detect
    prompt: |
      scan the repo
  - name: fix
    filter: failures
    prompt: |
      fix what detect found
RECIPE

assert_untouched_session() {
  local label="$1"
  local verb
  for verb in send-keys attach new-session kill-session split-window; do
    if grep -q "^tmux $verb" "$TMUX_LOG"; then
      echo "FAIL: $label ran 'tmux $verb' against the pre-existing session"
      sed 's/^/    /' "$TMUX_LOG"
      FAILED=1
    fi
  done
}

cd "$PROJECT_DIR"

# --- plain recipe -----------------------------------------------------------
: > "$TMUX_LOG"
set +e
out=$("$ROOT_DIR/broadside" --dry-run recipe run git-status --yes 2>&1)
status=$?
set -e

if [[ $status -ne 0 ]]; then
  echo "FAIL: dry-run recipe run exited $status (want 0)"
  echo "$out" | sed 's/^/    /'
  FAILED=1
fi
if ! grep -q "Would create session" <<<"$out"; then
  echo "FAIL: dry-run recipe run printed no launch preview"
  echo "$out" | sed 's/^/    /'
  FAILED=1
fi
if ! grep -q "Would broadcast" <<<"$out"; then
  echo "FAIL: dry-run recipe run printed no broadcast preview"
  echo "$out" | sed 's/^/    /'
  FAILED=1
fi
if ! grep -q "Check the git status of this project" <<<"$out"; then
  echo "FAIL: dry-run recipe run did not preview the recipe prompt text"
  echo "$out" | sed 's/^/    /'
  FAILED=1
fi
if ! grep -q "Preview only" <<<"$out"; then
  echo "FAIL: dry-run recipe run printed no preview-only warning"
  echo "$out" | sed 's/^/    /'
  FAILED=1
fi
if grep -q "No tmux session found" <<<"$out" || grep -q "No broadside session" <<<"$out"; then
  echo "FAIL: dry-run recipe run demanded a session"
  echo "$out" | sed 's/^/    /'
  FAILED=1
fi
assert_untouched_session "dry-run recipe run"

# --- staged recipe ----------------------------------------------------------
: > "$TMUX_LOG"
set +e
out=$("$ROOT_DIR/broadside" --dry-run recipe run staged --yes 2>&1)
status=$?
set -e

if [[ $status -ne 0 ]]; then
  echo "FAIL: dry-run staged recipe exited $status (want 0)"
  echo "$out" | sed 's/^/    /'
  FAILED=1
fi
if ! grep -q "Stage 1/2: detect" <<<"$out" || ! grep -q "Stage 2/2: fix" <<<"$out"; then
  echo "FAIL: dry-run staged recipe did not preview both stages"
  echo "$out" | sed 's/^/    /'
  FAILED=1
fi
if ! grep -q "scan the repo" <<<"$out"; then
  echo "FAIL: dry-run staged recipe did not preview the stage prompt"
  echo "$out" | sed 's/^/    /'
  FAILED=1
fi
assert_untouched_session "dry-run staged recipe"

cd /
rm -rf "$TMP_DIR"

if [[ $FAILED -eq 0 ]]; then
  echo "PASS: dry-run recipe run previews every step and never touches a session"
  exit 0
fi
exit 1
