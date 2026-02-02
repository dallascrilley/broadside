#!/bin/bash
# Provider: Gemini

provider_gemini_check() {
  command -v gemini &>/dev/null || die 3 "Gemini CLI not found. Ensure 'gemini' is on PATH."
}

provider_gemini_command() {
  local model=$1
  echo "gemini --yolo --model $model"
}
