#!/bin/bash
# UI helpers: colors, logging, and output formatting
# shellcheck disable=SC2034

# Colors (respect NO_COLOR, dumb terminals, and non-tty stdout).
# Values use ANSI-C quoting ($'...') so they hold real escape bytes. That keeps
# `echo -e` working and also makes them render inside plain `cat <<EOF` heredocs
# (every `usage()` in this repo), which would otherwise print literal \033.
if [[ -z "${NO_COLOR:-}" ]] && [[ "${TERM:-}" != "dumb" ]] && [[ -t 1 ]]; then
  RED=$'\033[0;31m'
  GREEN=$'\033[0;32m'
  YELLOW=$'\033[0;33m'
  BLUE=$'\033[0;34m'
  CYAN=$'\033[0;36m'
  BOLD=$'\033[1m'
  DIM=$'\033[2m'
  NC=$'\033[0m' # No Color
else
  RED='' GREEN='' YELLOW='' BLUE='' CYAN='' BOLD='' DIM='' NC=''
fi

# Logging state
VERBOSE=${VERBOSE:-false}
QUIET=${QUIET:-false}
DRY_RUN=${DRY_RUN:-false}

# Check if dry-run mode is active
is_dry_run() {
  [[ "$DRY_RUN" == "true" ]]
}

# Log a dry-run action (what would happen)
log_dry_run() {
  echo -e "${YELLOW}[DRY RUN]${NC} $*" >&2
}

log_info() {
  [[ "$QUIET" == "true" ]] && return
  echo -e "${BLUE}→${NC} $*"
}

log_success() {
  [[ "$QUIET" == "true" ]] && return
  echo -e "${GREEN}✓${NC} $*"
}

log_warn() {
  echo -e "${YELLOW}⚠${NC} $*" >&2
}

log_error() {
  echo -e "${RED}✗${NC} $*" >&2
}

log_verbose() {
  [[ "$VERBOSE" == "true" ]] && echo -e "${DIM}$*${NC}" || true
}

# Error exit with code
die() {
  local code=$1
  shift
  log_error "$@"
  exit "$code"
}
