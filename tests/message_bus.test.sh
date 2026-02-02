#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)"
TMP_DIR="$(mktemp -d)"

export HOME="$TMP_DIR/home"
mkdir -p "$HOME"

# shellcheck source=../lib/common.sh
source "$ROOT_DIR/lib/common.sh"
# shellcheck source=../commands/msg.sh
source "$ROOT_DIR/commands/msg.sh"

cmd_msg publish --topic discoveries --text "Found auth pattern in utils/auth.ts"

MESSAGE_DIR="$HOME/.config/tmux-wizard/message-bus/discoveries"
MESSAGE_FILE="$(ls "$MESSAGE_DIR" | head -1)"
if [[ -z "$MESSAGE_FILE" ]]; then
  echo "FAIL: message file not created"
  exit 1
fi

OUTPUT="$(cmd_msg subscribe --topic discoveries)"
echo "$OUTPUT" | grep -q "Found auth pattern in utils/auth.ts"

touch -t 200001010000 "$MESSAGE_DIR/$MESSAGE_FILE"
cmd_msg subscribe --topic discoveries --ttl 1 >/dev/null 2>&1

if ls "$MESSAGE_DIR" | grep -q .; then
  echo "FAIL: expired message not removed"
  exit 1
fi

rm -rf "$TMP_DIR"
