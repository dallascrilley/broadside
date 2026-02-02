#!/bin/bash
# Provider: OpenCode

provider_opencode_check() {
  command -v opencode &>/dev/null || die 3 "OpenCode CLI not found. Ensure 'opencode' is on PATH."
}

provider_opencode_command() {
  local model=$1
  echo "opencode --model $model"
}
