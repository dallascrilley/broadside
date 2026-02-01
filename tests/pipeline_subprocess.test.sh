#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)"
TMP_DIR="$(mktemp -d)"
BIN_DIR="$TMP_DIR/bin"
WIZARD_LOG="$TMP_DIR/wizard.log"
WORK_DIR="$TMP_DIR/work"
SCRIPT_DIR_STUB="$TMP_DIR/stub"

mkdir -p "$BIN_DIR" "$WORK_DIR" "$SCRIPT_DIR_STUB"

cat > "$SCRIPT_DIR_STUB/wizard" <<'WIZARD'
#!/bin/bash
set -euo pipefail

LOG_FILE="${WIZARD_LOG}"
CMD="$1"
shift || true

echo "$CMD $*" >> "$LOG_FILE"

case "$CMD" in
  launch)
    mkdir -p "$HOME/.config/tmux-wizard"
    echo '{"session":"wizard-test"}' > "$HOME/.config/tmux-wizard/current-session.json"
    ;;
  capture)
    mkdir -p ./wizard-output/2026-02-01-000000
    ;;
esac

exit 0
WIZARD
chmod +x "$SCRIPT_DIR_STUB/wizard"

cat > "$BIN_DIR/tmux" <<'TMUX'
#!/bin/bash
case "$1" in
  has-session)
    exit 0
    ;;
  list-sessions)
    echo "wizard-test"
    ;;
  *)
    exit 0
    ;;
esac
TMUX
chmod +x "$BIN_DIR/tmux"

export PATH="$BIN_DIR:$PATH"
export HOME="$TMP_DIR/home"
export WIZARD_LOG

mkdir -p "$HOME"

# shellcheck source=../lib/common.sh
source "$ROOT_DIR/lib/common.sh"
# shellcheck source=../commands/pipeline.sh
source "$ROOT_DIR/commands/pipeline.sh"

SCRIPT_DIR="$SCRIPT_DIR_STUB"

cd "$WORK_DIR"
cmd_pipeline --prompt "hello" --keep-session

grep -q "launch" "$WIZARD_LOG"
grep -q "broadcast" "$WIZARD_LOG"
grep -q "wait" "$WIZARD_LOG"
grep -q "capture" "$WIZARD_LOG"
grep -q "kill" "$WIZARD_LOG" || true

test -d "$WORK_DIR/wizard-output/2026-02-01-000000"

rm -rf "$TMP_DIR"
