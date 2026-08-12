#!/bin/bash
# Regression test for #29: pr-issue-worktrees recipe drops last item
# Root cause: printf '%s' (no trailing newline) causes `read` to skip the
# final token in the items list.
#
# This test calls the actual recipe_prepare_worktrees function with stubbed
# git/gh binaries to verify the production parsing code.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null && pwd)"
TMP_DIR="$(mktemp -d)"
BIN_DIR="$TMP_DIR/bin"
FAKE_REPO="$TMP_DIR/repo"

cleanup() { rm -rf "$TMP_DIR"; }
trap cleanup EXIT

mkdir -p "$BIN_DIR" "$FAKE_REPO"

# Stub git — handles rev-parse, show-ref, remote, worktree add
cat > "$BIN_DIR/git" <<GITSTUB
#!/bin/bash
case "\$1" in
  rev-parse)
    if [[ "\${2:-}" == "--show-toplevel" ]]; then
      echo "$FAKE_REPO"
    elif [[ "\${2:-}" == "--abbrev-ref" ]]; then
      echo "main"
    fi
    ;;
  worktree)
    if [[ "\${2:-}" == "add" ]]; then
      # Parse args to find the path and create it
      shift 2
      wt_path=""
      while [[ \$# -gt 0 ]]; do
        case "\$1" in
          -b) shift 2 ;;
          *) wt_path="\$1"; break ;;
        esac
      done
      [[ -n "\$wt_path" ]] && mkdir -p "\$wt_path"
    fi
    ;;
  show-ref) exit 1 ;;
  symbolic-ref) exit 1 ;;
  remote) echo "  HEAD branch: main" ;;
esac
exit 0
GITSTUB
chmod +x "$BIN_DIR/git"

# Stub gh — returns minimal issue info
cat > "$BIN_DIR/gh" <<'GHSTUB'
#!/bin/bash
case "$1" in
  issue)
    if [[ "${2:-}" == "view" ]]; then
      number="${3:-0}"
      case "${4:-}" in
        --json)
          jq_expr="${6:-}"
          case "$jq_expr" in
            .title) echo "Issue $number title" ;;
            .url)   echo "https://github.com/test/repo/issues/$number" ;;
          esac
          ;;
      esac
    fi
    ;;
esac
exit 0
GHSTUB
chmod +x "$BIN_DIR/gh"

export PATH="$BIN_DIR:$PATH"
export HOME="$TMP_DIR/home"
export BROADSIDE_RECIPES_DIR="$HOME/.config/broadside/recipes"
mkdir -p "$BROADSIDE_RECIPES_DIR"

# Source production code
# shellcheck source=lib/common.sh
source "$ROOT_DIR/lib/common.sh"
# shellcheck source=commands/recipe.sh
source "$ROOT_DIR/commands/recipe.sh"

cd "$FAKE_REPO"

# Use separate worktree roots per test to avoid timestamp collisions
WT_ROOT_1="$TMP_DIR/wt1"
WT_ROOT_2="$TMP_DIR/wt2"
WT_ROOT_3="$TMP_DIR/wt3"

# --- Test 1: 3 items ---
run_dir=$(recipe_prepare_worktrees "issue:20,issue:21,issue:22" "$WT_ROOT_1" "broadside" "main")

actual=$(find "$run_dir" -mindepth 1 -maxdepth 1 -type d ! -name '.*' | wc -l | tr -d ' ')
if [[ "$actual" -ne 3 ]]; then
  echo "FAIL: 3-item test — expected 3 worktree dirs, got $actual"
  ls -la "$run_dir"
  exit 1
fi

# --- Test 2: 2 items ---
run_dir2=$(recipe_prepare_worktrees "issue:10,issue:42" "$WT_ROOT_2" "broadside" "main")

actual2=$(find "$run_dir2" -mindepth 1 -maxdepth 1 -type d ! -name '.*' | wc -l | tr -d ' ')
if [[ "$actual2" -ne 2 ]]; then
  echo "FAIL: 2-item test — expected 2 worktree dirs, got $actual2"
  ls -la "$run_dir2"
  exit 1
fi

# --- Test 3: 1 item (degenerate case from the issue) ---
run_dir3=$(recipe_prepare_worktrees "issue:99" "$WT_ROOT_3" "broadside" "main")

actual3=$(find "$run_dir3" -mindepth 1 -maxdepth 1 -type d ! -name '.*' | wc -l | tr -d ' ')
if [[ "$actual3" -ne 1 ]]; then
  echo "FAIL: 1-item test — expected 1 worktree dir, got $actual3"
  ls -la "$run_dir3"
  exit 1
fi

echo "PASS: All item counts correct (3, 2, 1) — called recipe_prepare_worktrees"
