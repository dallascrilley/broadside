#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null && pwd)"
TMP_DIR="$(mktemp -d)"
BIN_DIR="$TMP_DIR/bin"

mkdir -p "$BIN_DIR"

cat > "$BIN_DIR/codex" <<'CODEX'
#!/bin/bash
exit 0
CODEX
chmod +x "$BIN_DIR/codex"

export PATH="$BIN_DIR:$PATH"
export HOME="$TMP_DIR/home"
mkdir -p "$HOME"

BASE_DIR="$TMP_DIR/projects"
mkdir -p "$BASE_DIR/app-one"

output="$(
  set +e
  bash -c "source \"$ROOT_DIR/lib/common.sh\"; source \"$ROOT_DIR/commands/launch.sh\"; cmd_launch \"$BASE_DIR\" --codex --no-attach" 2>&1
  echo "__EXIT_CODE:$?"
)"

echo "$output" | grep -q "Model required for provider 'codex'"
echo "$output" | grep -q "__EXIT_CODE:2"
