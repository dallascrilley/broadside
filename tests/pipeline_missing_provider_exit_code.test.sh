#!/bin/bash
# README documents exit 3 for a missing dependency (provider CLI). `launch`
# already exits 3; `pipeline` used to flatten it to 1 because _pipeline_fail
# always called `die 1`. The launch step's exit code must propagate.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)"
TMP_DIR="$(mktemp -d)"
BIN_DIR="$TMP_DIR/bin"
PROJECT_DIR="$TMP_DIR/project"
FAILED=0

mkdir -p "$BIN_DIR" "$PROJECT_DIR/app-one"

cat > "$BIN_DIR/tmux" <<'TMUX'
#!/bin/bash
case "$1" in
  has-session) exit 1 ;;
  list-sessions) exit 1 ;;
  *) exit 0 ;;
esac
TMUX
chmod +x "$BIN_DIR/tmux"

jq_bin=$(command -v jq) && ln -sf "$jq_bin" "$BIN_DIR/jq"

# tmux and jq present, no claude/codex/gemini/opencode anywhere on PATH.
export PATH="$BIN_DIR:/usr/bin:/bin"
export HOME="$TMP_DIR/home"
mkdir -p "$HOME"

cd "$PROJECT_DIR"

set +e
out=$("$ROOT_DIR/broadside" pipeline --prompt "test" "$PROJECT_DIR" 2>&1)
status=$?
set -e

if [[ $status -ne 3 ]]; then
  echo "FAIL: pipeline with no provider CLI exited $status (want 3, per README exit codes)"
  echo "$out" | sed 's/^/    /'
  FAILED=1
fi

if ! grep -q "Pipeline failed at step: launch" <<<"$out"; then
  echo "FAIL: pipeline did not name the failing step"
  echo "$out" | sed 's/^/    /'
  FAILED=1
fi

cd /
rm -rf "$TMP_DIR"

if [[ $FAILED -eq 0 ]]; then
  echo "PASS: a missing provider CLI propagates exit 3 through pipeline"
  exit 0
fi
exit 1
