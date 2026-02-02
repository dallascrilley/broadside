#!/bin/bash
# Provider: Claude

provider_claude_check() {
  command -v claude &>/dev/null || die 3 "Claude CLI not found. Install from: https://claude.ai/download"
}

provider_claude_command() {
  local model=$1
  echo "claude --dangerously-skip-permissions --model $model"
}

provider_claude_validate_model() {
  case $1 in
    haiku|sonnet|opus) return 0 ;;
    *) return 1 ;;
  esac
}
