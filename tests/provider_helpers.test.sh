#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null && pwd)"
# shellcheck source=lib/common.sh
source "$ROOT_DIR/lib/common.sh"

assert_eq() {
  local expected="$1"
  local actual="$2"
  if [[ "$expected" != "$actual" ]]; then
    echo "Expected '$expected' but got '$actual'" >&2
    exit 1
  fi
}

assert_ok() {
  if ! "$@"; then
    echo "Expected success but failed: $*" >&2
    exit 1
  fi
}

assert_fail() {
  if "$@"; then
    echo "Expected failure but succeeded: $*" >&2
    exit 1
  fi
}

assert_ok validate_model_for_provider claude haiku
assert_fail validate_model_for_provider claude gpt-4.1
assert_ok validate_model_for_provider codex gpt-4.1

assert_eq "claude --dangerously-skip-permissions --model haiku" "$(build_provider_command claude haiku)"
assert_eq "codex --model gpt-4.1" "$(build_provider_command codex gpt-4.1)"
assert_eq "gemini --yolo --model gemini-2.0-flash" "$(build_provider_command gemini gemini-2.0-flash)"
assert_eq "opencode --model o4-mini" "$(build_provider_command opencode o4-mini)"
