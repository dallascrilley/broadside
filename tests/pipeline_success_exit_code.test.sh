#!/bin/bash
# A fully successful `broadside pipeline` run must exit 0.
#
# Regression: the function used to end with two trailing `[[ ]] && echo ...`
# short-circuits. Without --keep-session the last one is false, `&&`
# short-circuits, and 1 became the function's return status - AFTER
# "Pipeline complete" had printed and pipeline.completed had been emitted. Every
# pre-existing pipeline test passed --keep-session, so none of them ever
# exercised the failing branch.
#
# Both directions are asserted here because a naive `return 0` at the end would
# also have to keep the --keep-session path working.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)"
TMP_DIR="$(mktemp -d)"
BIN_DIR="$TMP_DIR/bin"
BROADSIDE_LOG="$TMP_DIR/broadside.log"
WORK_DIR="$TMP_DIR/work"
SCRIPT_DIR_STUB="$TMP_DIR/stub"
FAILED=0

mkdir -p "$BIN_DIR" "$WORK_DIR" "$SCRIPT_DIR_STUB"

# Stub provider/broadside: records the sub-commands the pipeline drives and
# succeeds at every stage, so the run under test is unambiguously a success.
cat > "$SCRIPT_DIR_STUB/broadside" <<'BROADSIDE'
#!/bin/bash
set -euo pipefail
CMD="$1"
shift || true
echo "$CMD" >> "$BROADSIDE_LOG"
case "$CMD" in
  launch)
    mkdir -p "$HOME/.config/broadside"
    echo '{"session":"broadside-test"}' > "$HOME/.config/broadside/current-session.json"
    ;;
  capture)
    mkdir -p ./broadside-output/2026-02-01-000000
    ;;
esac
exit 0
BROADSIDE
chmod +x "$SCRIPT_DIR_STUB/broadside"

cat > "$BIN_DIR/tmux" <<'TMUX'
#!/bin/bash
case "$1" in
  has-session) exit 0 ;;
  list-sessions) echo "broadside-test" ;;
  list-panes) echo "%0"; echo "%1" ;;
  *) exit 0 ;;
esac
TMUX
chmod +x "$BIN_DIR/tmux"

jq_bin=$(command -v jq) && ln -sf "$jq_bin" "$BIN_DIR/jq"

export PATH="$BIN_DIR:$PATH"
export HOME="$TMP_DIR/home"
export BROADSIDE_LOG
export NO_COLOR=1
mkdir -p "$HOME"

# shellcheck source=../lib/common.sh
source "$ROOT_DIR/lib/common.sh"
# shellcheck source=../commands/pipeline.sh
source "$ROOT_DIR/commands/pipeline.sh"

SCRIPT_DIR="$SCRIPT_DIR_STUB"
cd "$WORK_DIR"

run_pipeline() {
  # Run in a subshell so `set -e` in this test cannot swallow the status we are
  # trying to measure, and capture output for the completion-banner assertion.
  set +e
  RUN_OUT=$( (cmd_pipeline "$@") 2>&1 )
  RUN_STATUS=$?
  set -e
}

# --- Case 1: success path WITHOUT --keep-session must exit 0 ---
: > "$BROADSIDE_LOG"
rm -rf "$WORK_DIR/broadside-output"
run_pipeline --prompt "hello"

if [[ $RUN_STATUS -ne 0 ]]; then
  echo "FAIL: successful pipeline without --keep-session exited $RUN_STATUS (want 0)"
  echo "$RUN_OUT" | sed 's/^/    /'
  FAILED=1
fi

if ! grep -q "Pipeline complete" <<<"$RUN_OUT"; then
  echo "FAIL: pipeline did not reach the completion banner"
  echo "$RUN_OUT" | sed 's/^/    /'
  FAILED=1
fi

# Without --keep-session the pipeline owns the session and must tear it down.
if ! grep -qx "kill" "$BROADSIDE_LOG"; then
  echo "FAIL: pipeline without --keep-session never killed the session"
  sed 's/^/    /' "$BROADSIDE_LOG"
  FAILED=1
fi

if grep -q "kept alive" <<<"$RUN_OUT"; then
  echo "FAIL: pipeline without --keep-session claimed the session was kept alive"
  echo "$RUN_OUT" | sed 's/^/    /'
  FAILED=1
fi

# --- Case 2: inverse - WITH --keep-session, still exit 0, session left alone ---
: > "$BROADSIDE_LOG"
rm -rf "$WORK_DIR/broadside-output"
run_pipeline --prompt "hello" --keep-session

if [[ $RUN_STATUS -ne 0 ]]; then
  echo "FAIL: successful pipeline with --keep-session exited $RUN_STATUS (want 0)"
  echo "$RUN_OUT" | sed 's/^/    /'
  FAILED=1
fi

if grep -qx "kill" "$BROADSIDE_LOG"; then
  echo "FAIL: --keep-session still killed the session"
  sed 's/^/    /' "$BROADSIDE_LOG"
  FAILED=1
fi

if ! grep -q "kept alive" <<<"$RUN_OUT"; then
  echo "FAIL: --keep-session did not report the session as kept alive"
  echo "$RUN_OUT" | sed 's/^/    /'
  FAILED=1
fi

cd /
rm -rf "$TMP_DIR"

if [[ $FAILED -eq 0 ]]; then
  echo "PASS: pipeline exits 0 on the success path with and without --keep-session"
  exit 0
fi
exit 1
