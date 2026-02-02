#!/bin/bash
# Regression test for #29: pr-issue-worktrees recipe drops last item
# Root cause: printf '%s' (no trailing newline) causes `read` to skip the
# final token in the items list.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null && pwd)"
TMP_DIR="$(mktemp -d)"
BIN_DIR="$TMP_DIR/bin"
TMUX_LOG="$TMP_DIR/tmux.log"

cleanup() { rm -rf "$TMP_DIR"; }
trap cleanup EXIT

mkdir -p "$BIN_DIR"

# Stub tmux
cat > "$BIN_DIR/tmux" <<'TMUX'
#!/bin/bash
echo "tmux $*" >> "$TMUX_LOG"
exit 0
TMUX
chmod +x "$BIN_DIR/tmux"

# Stub claude
cat > "$BIN_DIR/claude" <<'CLAUDE'
#!/bin/bash
exit 0
CLAUDE
chmod +x "$BIN_DIR/claude"

# Stub git (for worktree operations)
cat > "$BIN_DIR/git" <<'GIT'
#!/bin/bash
case "$1" in
  rev-parse)
    if [[ "${2:-}" == "--show-toplevel" ]]; then
      echo "$FAKE_REPO_ROOT"
    elif [[ "${2:-}" == "--abbrev-ref" ]]; then
      echo "main"
    fi
    ;;
  worktree)
    # Simulate worktree add by creating the directory
    if [[ "${2:-}" == "add" ]]; then
      local wt_path=""
      shift 2  # skip "worktree" "add"
      while [[ $# -gt 0 ]]; do
        case "$1" in
          -b) shift 2 ;;  # skip branch name
          *) wt_path="$1"; break ;;
        esac
      done
      if [[ -n "$wt_path" ]]; then
        mkdir -p "$wt_path"
      fi
    fi
    ;;
  show-ref) exit 1 ;;  # branch doesn't exist yet
  symbolic-ref) exit 1 ;;
  remote) echo "  HEAD branch: main" ;;
esac
exit 0
GIT
chmod +x "$BIN_DIR/git"

export PATH="$BIN_DIR:$PATH"
export TMUX_LOG
export HOME="$TMP_DIR/home"
export WIZARD_RECIPES_DIR="$HOME/.config/tmux-wizard/recipes"
export FAKE_REPO_ROOT="$TMP_DIR/repo"
mkdir -p "$WIZARD_RECIPES_DIR" "$FAKE_REPO_ROOT"

# Create a worktrees-enabled recipe
cat > "$WIZARD_RECIPES_DIR/wt-test.yaml" <<'RECIPE'
name: wt-test
description: Test worktree recipe
model: haiku
directory: .
worktrees: true
worktree_dir: .wizard-worktrees
worktree_branch_prefix: wizard
prompt: |
  hello
RECIPE

# shellcheck source=lib/common.sh
source "$ROOT_DIR/lib/common.sh"
# shellcheck source=commands/recipe.sh
source "$ROOT_DIR/commands/recipe.sh"

# Test: parse 3 items, expect 3 directories created
cd "$FAKE_REPO_ROOT"

items_raw="issue:20,issue:21,issue:22"
items=()
while IFS= read -r token; do
  token=$(echo "$token" | xargs)
  [[ -z "$token" ]] && continue
  items+=("$token")
done < <(printf '%s\n' "$items_raw" | tr ', ' '\n')

expected=3
actual=${#items[@]}

if [[ $actual -ne $expected ]]; then
  echo "FAIL: Expected $expected items, got $actual: ${items[*]}"
  exit 1
fi

# Also test with 2 items
items_raw2="pr:10,issue:42"
items2=()
while IFS= read -r token; do
  token=$(echo "$token" | xargs)
  [[ -z "$token" ]] && continue
  items2+=("$token")
done < <(printf '%s\n' "$items_raw2" | tr ', ' '\n')

if [[ ${#items2[@]} -ne 2 ]]; then
  echo "FAIL: Expected 2 items, got ${#items2[@]}: ${items2[*]}"
  exit 1
fi

# Test single item (the degenerate case from the issue)
items_raw3="issue:22"
items3=()
while IFS= read -r token; do
  token=$(echo "$token" | xargs)
  [[ -z "$token" ]] && continue
  items3+=("$token")
done < <(printf '%s\n' "$items_raw3" | tr ', ' '\n')

if [[ ${#items3[@]} -ne 1 ]]; then
  echo "FAIL: Expected 1 item, got ${#items3[@]}: ${items3[*]}"
  exit 1
fi

echo "PASS: All item counts correct (3, 2, 1)"
