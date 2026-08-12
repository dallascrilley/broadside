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

# Minimal behavior for plan runner tests:
# - `has-session` should return non-zero to indicate session does not exist.
if [[ "${1:-}" == "has-session" ]]; then
  exit 1
fi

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
mkdir -p "$HOME"

REPO="$TMP_DIR/repo"
mkdir -p "$REPO"
cd "$REPO"
git init -q
git config user.email "test@example.com"
git config user.name "Test"
echo "ok" > README.md
git add README.md
git commit -q -m "init"

PLAN="$TMP_DIR/plan.json"
cat > "$PLAN" <<'JSON'
{
  "version": 1,
  "worktree": { "base_ref": "HEAD" },
  "sessions": [
    {
      "session": "broadside-haiku-demo",
      "provider": "claude",
      "model": "haiku",
      "sync": true,
      "tasks": [
        {
          "id": "t1",
          "path": ".worktrees/demo/wt-t1",
          "branch": "broadside/demo-t1",
          "prompt": "Do task 1"
        },
        {
          "id": "t2",
          "path": ".worktrees/demo/wt-t2",
          "branch": "broadside/demo-t2",
          "prompt": "Do task 2"
        }
      ]
    }
  ]
}
JSON

# shellcheck source=lib/common.sh
source "$ROOT_DIR/lib/common.sh"
# shellcheck source=commands/plan.sh
source "$ROOT_DIR/commands/plan.sh"

cmd_plan run --file "$PLAN" --no-prompts

test -d "$REPO/.worktrees/demo/wt-t1"
test -d "$REPO/.worktrees/demo/wt-t2"

jq -e '.task_id == "t1"' "$REPO/.worktrees/demo/wt-t1/.broadside-task" >/dev/null
jq -e '.branch == "broadside/demo-t1"' "$REPO/.worktrees/demo/wt-t1/.broadside-task" >/dev/null

grep -q "new-session" "$TMUX_LOG"
grep -q "split-window" "$TMUX_LOG"
