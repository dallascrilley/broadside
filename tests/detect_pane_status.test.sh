#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)"
TMP_DIR="$(mktemp -d)"
BIN_DIR="$TMP_DIR/bin"

mkdir -p "$BIN_DIR"

cat > "$BIN_DIR/tmux" <<'TMUX'
#!/bin/bash
case "$1" in
  display-message)
    echo "$PANE_PID"
    ;;
  capture-pane)
    printf "%b" "$PANE_OUTPUT"
    ;;
  *)
    exit 0
    ;;
esac
TMUX
chmod +x "$BIN_DIR/tmux"

export PATH="$BIN_DIR:/usr/bin:/bin"
export PANE_PID="$$"

# shellcheck source=lib/common.sh
source "$ROOT_DIR/lib/common.sh"

ERRORS=0

export PANE_OUTPUT=$'line one\nline two\n> '
RESULT=$(detect_pane_status "%1")
if [[ "$RESULT" != "idle" ]]; then
  echo "FAIL: expected idle, got '$RESULT'"
  ERRORS=$((ERRORS + 1))
fi

export PANE_OUTPUT=$'thinking...\nprocessing...\n'
RESULT=$(detect_pane_status "%1")
if [[ "$RESULT" != "busy" ]]; then
  echo "FAIL: expected busy, got '$RESULT'"
  ERRORS=$((ERRORS + 1))
fi

RESULT=$(analyze_pane_content $'line one\nline two\n> ')
if [[ "$RESULT" != "idle" ]]; then
  echo "FAIL: expected analyze_pane_content idle, got '$RESULT'"
  ERRORS=$((ERRORS + 1))
fi

RESULT=$(analyze_pane_content $'thinking...\nprocessing...\n')
if [[ "$RESULT" != "busy" ]]; then
  echo "FAIL: expected analyze_pane_content busy, got '$RESULT'"
  ERRORS=$((ERRORS + 1))
fi

rm -rf "$TMP_DIR"

if [[ $ERRORS -eq 0 ]]; then
  exit 0
else
  echo "FAIL: $ERRORS detect_pane_status test(s) failed"
  exit 1
fi
