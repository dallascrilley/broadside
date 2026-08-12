#!/bin/bash
# broadside runs under `set -eo pipefail`. get_broadside_session returns
# non-zero when no session exists, so a bare `session=$(get_broadside_session)`
# let errexit kill the pipeline before it could report anything: exit 1, no
# message, no pipeline.failed event. The substitution must be guarded so the
# failure stays visible to both the user and the event log.
#
# This drives the real `broadside` entrypoint rather than sourcing the command,
# because the bug only exists under the entrypoint's own errexit setting.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)"
TMP_DIR="$(mktemp -d)"
BIN_DIR="$TMP_DIR/bin"
PROJECT_DIR="$TMP_DIR/project"
FAILED=0

mkdir -p "$BIN_DIR" "$PROJECT_DIR/app-one"

# tmux accepts every mutation but never reports a live session - what a crashed
# provider, a session killed underneath the run, or a stale state file looks
# like from broadside's side.
cat > "$BIN_DIR/tmux" <<'TMUX'
#!/bin/bash
case "$1" in
  has-session) exit 1 ;;
  list-sessions) exit 1 ;;
  *) exit 0 ;;
esac
TMUX
chmod +x "$BIN_DIR/tmux"

# A provider CLI so `launch` itself succeeds and the run reaches the session
# lookup (the missing-provider path is covered separately).
cat > "$BIN_DIR/claude" <<'CLAUDE'
#!/bin/bash
exit 0
CLAUDE
chmod +x "$BIN_DIR/claude"

jq_bin=$(command -v jq) && ln -sf "$jq_bin" "$BIN_DIR/jq"

export PATH="$BIN_DIR:/usr/bin:/bin"
export HOME="$TMP_DIR/home"
mkdir -p "$HOME"

cd "$PROJECT_DIR"

set +e
out=$("$ROOT_DIR/broadside" pipeline --prompt "hello" "$PROJECT_DIR" 2>&1)
status=$?
set -e

if [[ $status -eq 0 ]]; then
  echo "FAIL: pipeline reported success with no session"
  echo "$out" | sed 's/^/    /'
  FAILED=1
fi

if ! grep -q "Pipeline failed at step: launch" <<<"$out"; then
  echo "FAIL: pipeline died without explaining why (exit $status)"
  echo "$out" | sed 's/^/    /'
  FAILED=1
fi

if ! grep -q "No session found after launch" <<<"$out"; then
  echo "FAIL: pipeline did not name the missing session as the reason"
  echo "$out" | sed 's/^/    /'
  FAILED=1
fi

events_file="$HOME/.config/broadside/events.jsonl"
if [[ ! -f "$events_file" ]]; then
  echo "FAIL: no events file was written"
  FAILED=1
elif ! grep -q '"pipeline.failed"' "$events_file"; then
  echo "FAIL: no pipeline.failed event was emitted"
  sed 's/^/    /' "$events_file"
  FAILED=1
fi

cd /
rm -rf "$TMP_DIR"

if [[ $FAILED -eq 0 ]]; then
  echo "PASS: a missing session after launch is reported and emits pipeline.failed"
  exit 0
fi
exit 1
