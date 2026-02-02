#!/bin/bash
# Provider: Codex

provider_codex_check() {
  command -v codex &>/dev/null || die 3 "Codex CLI not found. Ensure 'codex' is on PATH."
}

provider_codex_command() {
  local model=$1
  echo "codex --model $model"
}
