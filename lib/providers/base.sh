#!/bin/bash
# Provider interface and dynamic dispatch
#
# Each provider file must define:
#   provider_<name>_check   — verify CLI is installed (die 3 if not)
#   provider_<name>_command — echo the CLI invocation string for a given model
#   provider_<name>_validate_model — return 0 if model is valid, 1 otherwise
#
# Providers are auto-loaded from lib/providers/*.sh (excluding this file).

PROVIDERS_DIR="${SCRIPT_DIR}/lib/providers"

# Source all provider definitions
for _provider_file in "$PROVIDERS_DIR"/*.sh; do
  [[ "$(basename "$_provider_file")" == "base.sh" ]] && continue
  # shellcheck source=/dev/null
  source "$_provider_file"
done
unset _provider_file

# List of registered providers (derived from loaded files)
_registered_providers() {
  for _provider_file in "$PROVIDERS_DIR"/*.sh; do
    [[ "$(basename "$_provider_file")" == "base.sh" ]] && continue
    basename "$_provider_file" .sh
  done
}

# Check that a provider's CLI is installed
check_provider() {
  local provider=$1
  local fn="provider_${provider}_check"

  if ! declare -f "$fn" &>/dev/null; then
    local valid
    valid=$(_registered_providers | paste -sd ',' -)
    die 2 "Invalid provider: $provider. Must be one of: ${valid// /, }"
  fi

  "$fn"
}

# Build the CLI command string for a provider + model
build_provider_command() {
  local provider=$1
  local model=$2
  local fn="provider_${provider}_command"

  if ! declare -f "$fn" &>/dev/null; then
    return 1
  fi

  "$fn" "$model"
}

# Validate model for a given provider
validate_model_for_provider() {
  local provider=$1
  local model=$2
  local fn="provider_${provider}_validate_model"

  if declare -f "$fn" &>/dev/null; then
    "$fn" "$model"
  else
    return 0
  fi
}
