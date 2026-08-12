#!/bin/bash
# Test: report — HTML generation, escaping, diff line classes
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)"
TMP_DIR="$(mktemp -d)"
BIN_DIR="$TMP_DIR/bin"

mkdir -p "$BIN_DIR"

# Mock tmux
cat > "$BIN_DIR/tmux" <<'TMUX'
#!/bin/bash
case "$1" in
  has-session) exit 0 ;;
  *) exit 0 ;;
esac
TMUX
chmod +x "$BIN_DIR/tmux"

export PATH="$BIN_DIR:$PATH"
export HOME="$TMP_DIR/home"
export BROADSIDE_SESSION="broadside-test"
export NO_COLOR=1
mkdir -p "$HOME/.config/broadside"

# shellcheck source=../lib/common.sh
source "$ROOT_DIR/lib/common.sh"
# shellcheck source=../commands/report.sh
source "$ROOT_DIR/commands/report.sh"

ERRORS=0

# Test 1: html_escape handles ampersand
RESULT=$(html_escape 'A&B')
if [[ "$RESULT" != "A&amp;B" ]]; then
  echo "FAIL: html_escape ampersand got '$RESULT' expected 'A&amp;B'"
  ERRORS=$((ERRORS + 1))
fi

# Test 2: diff_line_class categorizes lines correctly
RESULT=$(diff_line_class "+added line")
if [[ "$RESULT" != "line-add" ]]; then
  echo "FAIL: diff_line_class('+added line') expected 'line-add' got '$RESULT'"
  ERRORS=$((ERRORS + 1))
fi

RESULT=$(diff_line_class "-removed line")
if [[ "$RESULT" != "line-del" ]]; then
  echo "FAIL: diff_line_class('-removed line') expected 'line-del' got '$RESULT'"
  ERRORS=$((ERRORS + 1))
fi

RESULT=$(diff_line_class "@@ -1,3 +1,4 @@")
if [[ "$RESULT" != "line-hunk" ]]; then
  echo "FAIL: diff_line_class('@@...') expected 'line-hunk' got '$RESULT'"
  ERRORS=$((ERRORS + 1))
fi

RESULT=$(diff_line_class "--- a/file.txt")
if [[ "$RESULT" != "file-header" ]]; then
  echo "FAIL: diff_line_class('--- a/file.txt') expected 'file-header' got '$RESULT'"
  ERRORS=$((ERRORS + 1))
fi

RESULT=$(diff_line_class " context line")
if [[ "$RESULT" != "" ]]; then
  echo "FAIL: diff_line_class(' context line') expected '' got '$RESULT'"
  ERRORS=$((ERRORS + 1))
fi

# Test 3: generate_html_header produces valid HTML structure
HEADER=$(generate_html_header "broadside-test" "2026-01-15 10:00:00")
if ! echo "$HEADER" | grep -q "<!DOCTYPE html>"; then
  echo "FAIL: HTML header missing DOCTYPE"
  ERRORS=$((ERRORS + 1))
fi
if ! echo "$HEADER" | grep -q "broadside-test"; then
  echo "FAIL: HTML header missing session name"
  ERRORS=$((ERRORS + 1))
fi
if ! echo "$HEADER" | grep -q "Broadside Diff Report"; then
  echo "FAIL: HTML header missing title"
  ERRORS=$((ERRORS + 1))
fi

# Test 4: generate_html_footer closes tags
FOOTER=$(generate_html_footer)
if ! echo "$FOOTER" | grep -q "</html>"; then
  echo "FAIL: HTML footer missing closing html tag"
  ERRORS=$((ERRORS + 1))
fi

# Test 5: Full report generation with mock git repos
REPO_DIR="$TMP_DIR/test-repo"
mkdir -p "$REPO_DIR"
cd "$REPO_DIR"
git init -q
git config user.email "test@test.com"
git config user.name "Test"
git commit --allow-empty -m "init" -q

# Create a change to show up in diff
echo "hello" > "$REPO_DIR/file.txt"
git add "$REPO_DIR/file.txt"

# Write session config with the repo
CONFIG_DIR="$HOME/.config/broadside"
cat > "$CONFIG_DIR/current-session.json" <<JSON
{"session":"broadside-test","directories":["$REPO_DIR"]}
JSON

OUTPUT_FILE="$TMP_DIR/report.html"
cmd_report --output "$OUTPUT_FILE" --no-open 2>/dev/null

if [[ ! -f "$OUTPUT_FILE" ]]; then
  echo "FAIL: report file not created"
  ERRORS=$((ERRORS + 1))
else
  if ! grep -q "<!DOCTYPE html>" "$OUTPUT_FILE"; then
    echo "FAIL: report missing DOCTYPE"
    ERRORS=$((ERRORS + 1))
  fi
  if ! grep -q "</html>" "$OUTPUT_FILE"; then
    echo "FAIL: report missing closing html tag"
    ERRORS=$((ERRORS + 1))
  fi
  if ! grep -q "test-repo" "$OUTPUT_FILE"; then
    echo "FAIL: report should contain repo name"
    ERRORS=$((ERRORS + 1))
  fi
fi

rm -rf "$TMP_DIR"

if [[ $ERRORS -eq 0 ]]; then
  exit 0
else
  echo "FAIL: $ERRORS report HTML test(s) failed"
  exit 1
fi
