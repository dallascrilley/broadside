#!/bin/bash
# --dry-run previews and executes nothing, so a missing provider CLI must warn
# rather than exit 3 - a preview is exactly how a cold user finds out what is
# missing. Also covers: broadside's own ./broadside-output artifacts are never
# enumerated as project directories.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null && pwd)"
TMP_DIR="$(mktemp -d)"
BIN_DIR="$TMP_DIR/bin"
FAILED=0

mkdir -p "$BIN_DIR"
cat > "$BIN_DIR/tmux" <<'TMUX'
#!/bin/bash
exit 0
TMUX
chmod +x "$BIN_DIR/tmux"

# jq is a hard dependency and may live outside /usr/bin.
jq_bin=$(command -v jq) && ln -sf "$jq_bin" "$BIN_DIR/jq"

# A PATH with tmux and jq but deliberately no claude/codex/gemini/opencode.
export PATH="$BIN_DIR:/usr/bin:/bin"
export HOME="$TMP_DIR/home"
mkdir -p "$HOME"

BASE_DIR="$TMP_DIR/projects"
mkdir -p "$BASE_DIR/app-one" "$BASE_DIR/app-two" "$BASE_DIR/broadside-output/20260201-000000"

set +e
out=$(DRY_RUN=true "$ROOT_DIR/broadside" --dry-run launch "$BASE_DIR" --no-attach 2>&1)
status=$?
set -e

if [[ $status -ne 0 ]]; then
  echo "FAIL: dry-run launch without a provider CLI exited $status (want 0)"
  echo "$out" | sed 's/^/    /'
  FAILED=1
fi

if ! grep -q "DRY RUN" <<<"$out"; then
  echo "FAIL: dry-run launch printed no preview"
  echo "$out" | sed 's/^/    /'
  FAILED=1
fi

if ! grep -qi "not found" <<<"$out"; then
  echo "FAIL: dry-run launch did not warn about the missing provider CLI"
  echo "$out" | sed 's/^/    /'
  FAILED=1
fi

if grep -q "broadside-output" <<<"$out"; then
  echo "FAIL: broadside-output was enumerated as a project directory"
  echo "$out" | sed 's/^/    /'
  FAILED=1
fi

if ! grep -q "Would create session" <<<"$out" || ! grep -q "with 2 panes" <<<"$out"; then
  echo "FAIL: expected exactly 2 panes (app-one, app-two)"
  echo "$out" | sed 's/^/    /'
  FAILED=1
fi

rm -rf "$TMP_DIR"

if [[ $FAILED -eq 0 ]]; then
  echo "PASS: dry-run launch previews without a provider CLI and skips broadside-output"
  exit 0
fi
exit 1
