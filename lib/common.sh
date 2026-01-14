#!/bin/bash
# Common utilities for tmux-wizard

# Version
export WIZARD_VERSION="1.0.0"

# Defaults (exported for subcommands)
export DEFAULT_MODEL="${WIZARD_MODEL:-haiku}"
export DEFAULT_MAX_PANES="${WIZARD_MAX_PANES:-8}"
RECIPES_DIR="${WIZARD_RECIPES_DIR:-$HOME/.config/tmux-wizard/recipes}"
CONFIG_DIR="${HOME}/.config/tmux-wizard"
SESSION_PREFIX="wizard"

# Colors (respect NO_COLOR)
if [[ -z "${NO_COLOR:-}" ]] && [[ "${TERM:-}" != "dumb" ]]; then
  RED='\033[0;31m'
  GREEN='\033[0;32m'
  YELLOW='\033[0;33m'
  BLUE='\033[0;34m'
  CYAN='\033[0;36m'
  BOLD='\033[1m'
  DIM='\033[2m'
  NC='\033[0m' # No Color
else
  RED='' GREEN='' YELLOW='' BLUE='' CYAN='' BOLD='' DIM='' NC=''
fi

# Logging
VERBOSE=false
QUIET=false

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

# Check dependencies
check_claude() {
  if ! command -v claude &>/dev/null; then
    die 3 "Claude CLI not found. Install from: https://claude.ai/download"
  fi
}

check_tmux() {
  if ! command -v tmux &>/dev/null; then
    die 1 "tmux not found. Install with: brew install tmux"
  fi
}

# Get current wizard session name
get_wizard_session() {
  local sessions
  sessions=$(tmux list-sessions -F '#{session_name}' 2>/dev/null | grep "^${SESSION_PREFIX}-" | head -1)
  echo "$sessions"
}

# Check if wizard session exists
has_wizard_session() {
  [[ -n "$(get_wizard_session)" ]]
}

# Require active wizard session
require_wizard_session() {
  if ! has_wizard_session; then
    die 4 "No wizard session active. Run 'wizard launch' first."
  fi
}

# Get pane info as JSON-like format
get_pane_info() {
  local session=$1
  tmux list-panes -t "$session" -F '#{pane_id}|#{pane_current_path}|#{pane_active}|#{pane_pid}'
}

# Expand glob patterns to directories
expand_pattern() {
  local base_dir=$1
  local pattern=$2

  if [[ -z "$pattern" ]]; then
    # Default: immediate subdirectories (mindepth 1 excludes base dir)
    find "$base_dir" -mindepth 1 -maxdepth 1 -type d ! -name '.*' | sort
  else
    # Glob pattern
    local expanded=()
    cd "$base_dir" || return 1
    for d in $pattern; do
      [[ -d "$d" ]] && expanded+=("$base_dir/$d")
    done
    printf '%s\n' "${expanded[@]}" | sort
  fi
}

# Ensure config directory exists
ensure_config_dir() {
  mkdir -p "$CONFIG_DIR" "$RECIPES_DIR"
}

# Parse global flags (call from main)
parse_global_flags() {
  while [[ $# -gt 0 ]]; do
    case $1 in
      -v|--verbose) VERBOSE=true; shift ;;
      -q|--quiet) QUIET=true; shift ;;
      --no-color) RED='' GREEN='' YELLOW='' BLUE='' CYAN='' BOLD='' DIM='' NC=''; shift ;;
      *) break ;;
    esac
  done
  echo "$@"
}
