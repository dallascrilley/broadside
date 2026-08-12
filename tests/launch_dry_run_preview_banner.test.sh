#!/bin/bash
# `--dry-run launch` must say, explicitly, that it executed nothing - the same
# closing banner pipeline and recipe print.
#
# Regression: the only preview-only wording launch produced came from the
# missing-provider warning, so a machine that already had the provider
# installed got a plausible-looking session preview with no signal that nothing
# ran. This test installs a stub provider precisely so that warning cannot fire.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)"
TMP_DIR="$(mktemp -d)"
BIN_DIR="$TMP_DIR/bin"
FAILED=0

mkdir -p "$BIN_DIR"
for stub in tmux claude; do
  printf '#!/bin/bash\nexit 0\n' > "$BIN_DIR/$stub"
  chmod +x "$BIN_DIR/$stub"
done

jq_bin=$(command -v jq) && ln -sf "$jq_bin" "$BIN_DIR/jq"

export PATH="$BIN_DIR:/usr/bin:/bin"
export HOME="$TMP_DIR/home"
export NO_COLOR=1
mkdir -p "$HOME"

BASE_DIR="$TMP_DIR/projects"
mkdir -p "$BASE_DIR/app-one" "$BASE_DIR/app-two"

set +e
out=$(DRY_RUN=true "$ROOT_DIR/broadside" --dry-run launch "$BASE_DIR" --no-attach 2>&1)
status=$?
set -e

if [[ $status -ne 0 ]]; then
  echo "FAIL: dry-run launch exited $status (want 0)"
  echo "$out" | sed 's/^/    /'
  FAILED=1
fi

# The provider stub exists, so this must NOT be the source of the wording.
if grep -qi "not found" <<<"$out"; then
  echo "FAIL: test setup wrong - provider stub was not picked up"
  echo "$out" | sed 's/^/    /'
  FAILED=1
fi

if ! grep -q "Preview only - nothing was executed" <<<"$out"; then
  echo "FAIL: dry-run launch printed no preview-only banner"
  echo "$out" | sed 's/^/    /'
  FAILED=1
fi

if ! grep -q "Would create session" <<<"$out"; then
  echo "FAIL: dry-run launch printed no session preview"
  echo "$out" | sed 's/^/    /'
  FAILED=1
fi

rm -rf "$TMP_DIR"

if [[ $FAILED -eq 0 ]]; then
  echo "PASS: dry-run launch prints the preview-only banner even with a provider installed"
  exit 0
fi
exit 1
