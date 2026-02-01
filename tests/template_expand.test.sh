#!/bin/bash
# Test: expand_template replaces variables correctly

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)"
TMP_DIR="$(mktemp -d)"
BIN_DIR="$TMP_DIR/bin"

mkdir -p "$BIN_DIR"

cat > "$BIN_DIR/tmux" <<'TMUX'
#!/bin/bash
if [[ "$1" == "display-message" ]]; then
  echo "${PANE_DIR}"
  exit 0
fi
exit 0
TMUX
chmod +x "$BIN_DIR/tmux"

cat > "$BIN_DIR/git" <<'GIT'
#!/bin/bash
if [[ "$1" == "-C" ]] && [[ "$3" == "branch" ]] && [[ "$4" == "--show-current" ]]; then
  echo "main"
  exit 0
fi
exit 0
GIT
chmod +x "$BIN_DIR/git"

export PATH="$BIN_DIR:$PATH"
export PANE_DIR="$TMP_DIR/test-project"
mkdir -p "$PANE_DIR"

# shellcheck source=../lib/common.sh
source "$ROOT_DIR/lib/common.sh"

ERRORS=0

# Test 1: Variables that look like template vars get replaced
template="Fix tests in {{basename}} on branch {{branch}} (pane {{index}})"
result=$(expand_template "$template" "%1" 2)
expected="Fix tests in test-project on branch main (pane 2)"
if [[ "$result" != "$expected" ]]; then
  echo "FAIL: template substitution"
  echo "  expected: $expected"
  echo "  got:      $result"
  ERRORS=$((ERRORS + 1))
fi

# Test 2: Template with no variables passes through unchanged
template_plain="No variables here"
result_plain=$(expand_template "$template_plain" "%1" 0)
if [[ "$result_plain" != "No variables here" ]]; then
  echo "FAIL: plain text should pass through unchanged"
  echo "  got: $result_plain"
  ERRORS=$((ERRORS + 1))
fi

# Test 3: Multiple occurrences of same variable
template_multi="{{basename}} and {{basename}} again"
result_multi=$(expand_template "$template_multi" "%1" 3)
expected_multi="test-project and test-project again"
if [[ "$result_multi" != "$expected_multi" ]]; then
  echo "FAIL: multiple occurrences"
  echo "  expected: $expected_multi"
  echo "  got:      $result_multi"
  ERRORS=$((ERRORS + 1))
fi

# Test 4: Template with path-like dir value
result_path=$(expand_template "Working in {{dir}}" "%1" 0)
expected_path="Working in $PANE_DIR"
if [[ "$result_path" != "$expected_path" ]]; then
  echo "FAIL: path substitution"
  echo "  expected: $expected_path"
  echo "  got:      $result_path"
  ERRORS=$((ERRORS + 1))
fi

rm -rf "$TMP_DIR"

if [[ $ERRORS -eq 0 ]]; then
  echo "PASS: all template tests passed"
  exit 0
else
  echo "FAIL: $ERRORS template test(s) failed"
  exit 1
fi
