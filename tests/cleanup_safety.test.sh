#!/bin/bash
# Test: cleanup — merged-only removal, skip active, dry-run, force
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)"
TMP_DIR="$(mktemp -d)"
BIN_DIR="$TMP_DIR/bin"
WORKTREE_ROOT="$TMP_DIR/broadside-worktrees"

mkdir -p "$BIN_DIR"

# Create fake worktree structure: run-*/issue-*
MERGED_WT="$WORKTREE_ROOT/run-01/issue-merged"
OPEN_WT="$WORKTREE_ROOT/run-01/issue-open"
NO_PR_WT="$WORKTREE_ROOT/run-02/issue-nope"

mkdir -p "$MERGED_WT" "$OPEN_WT" "$NO_PR_WT"

# Each worktree needs a .git file (marker for git worktree)
echo "gitdir: /tmp/fake" > "$MERGED_WT/.git"
echo "gitdir: /tmp/fake" > "$OPEN_WT/.git"
echo "gitdir: /tmp/fake" > "$NO_PR_WT/.git"

# Mock git — return branch names based on directory
cat > "$BIN_DIR/git" <<'GIT'
#!/bin/bash
case "$*" in
  *"issue-merged"*"rev-parse"*) echo "broadside/issue-merged" ;;
  *"issue-open"*"rev-parse"*)   echo "broadside/issue-open" ;;
  *"issue-nope"*"rev-parse"*)   echo "broadside/issue-nope" ;;
  *"worktree remove"*)          exit 0 ;;
  *"worktree prune"*)           exit 0 ;;
  *"branch -D"*)                exit 0 ;;
  *)                            exit 0 ;;
esac
GIT
chmod +x "$BIN_DIR/git"

# Mock gh — return PR status per branch
cat > "$BIN_DIR/gh" <<'GH'
#!/bin/bash
# Extract branch from arguments
ARGS="$*"
if echo "$ARGS" | grep -q "broadside/issue-merged"; then
  echo "MERGED|42"
elif echo "$ARGS" | grep -q "broadside/issue-open"; then
  echo "OPEN|99"
else
  echo ""
fi
GH
chmod +x "$BIN_DIR/gh"

export PATH="$BIN_DIR:$PATH"
export HOME="$TMP_DIR/home"
export NO_COLOR=1
mkdir -p "$HOME"

# shellcheck source=../lib/common.sh
source "$ROOT_DIR/lib/common.sh"
# shellcheck source=../commands/cleanup.sh
source "$ROOT_DIR/commands/cleanup.sh"

ERRORS=0

# Test 1: Dry-run doesn't delete anything
OUTPUT=$(cmd_cleanup --dry-run --dir "$WORKTREE_ROOT" 2>&1)
if [[ ! -d "$MERGED_WT" ]]; then
  echo "FAIL: dry-run should not delete worktrees"
  ERRORS=$((ERRORS + 1))
fi
if ! echo "$OUTPUT" | grep -qi "dry run"; then
  echo "FAIL: dry-run output should mention dry run"
  ERRORS=$((ERRORS + 1))
fi

# Test 2: Without --force, only merged PRs are removed
# (We check by verifying the logic path; actual removal uses git worktree remove
#  which is mocked. We verify open/no-pr worktrees show "skipped".)
OUTPUT=$(cmd_cleanup --dry-run --dir "$WORKTREE_ROOT" 2>&1)
if ! echo "$OUTPUT" | grep -q "would remove"; then
  echo "FAIL: merged worktree should be marked for removal"
  ERRORS=$((ERRORS + 1))
fi
if ! echo "$OUTPUT" | grep -q "skipped"; then
  echo "FAIL: open/no-PR worktrees should be skipped"
  ERRORS=$((ERRORS + 1))
fi

# Test 3: --force marks all for removal
OUTPUT=$(cmd_cleanup --dry-run --force --dir "$WORKTREE_ROOT" 2>&1)
WOULD_REMOVE=$(echo "$OUTPUT" | grep -c "would remove" || true)
if [[ "$WOULD_REMOVE" -lt 3 ]]; then
  echo "FAIL: --force should mark all 3 worktrees for removal, got $WOULD_REMOVE"
  ERRORS=$((ERRORS + 1))
fi

# Test 4: Missing worktree directory is handled gracefully
OUTPUT=$(cmd_cleanup --dir "$TMP_DIR/nonexistent" 2>&1)
# Should not error (exits 0)

rm -rf "$TMP_DIR"

if [[ $ERRORS -eq 0 ]]; then
  exit 0
else
  echo "FAIL: $ERRORS cleanup safety test(s) failed"
  exit 1
fi
