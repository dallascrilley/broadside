#!/bin/bash
# Common utilities for tmux-wizard
# shellcheck disable=SC2034

# Resolve script root directory if not set
if [[ -z "${SCRIPT_DIR:-}" ]]; then
  SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)"
fi

# Version
export WIZARD_VERSION="1.0.0"

# Defaults (exported for subcommands)
export DEFAULT_MODEL="${WIZARD_MODEL:-haiku}"
export DEFAULT_PROVIDER="${WIZARD_PROVIDER:-claude}"
export DEFAULT_MAX_PANES="${WIZARD_MAX_PANES:-8}"
RECIPES_DIR="${WIZARD_RECIPES_DIR:-$HOME/.config/tmux-wizard/recipes}"
CONFIG_DIR="${HOME}/.config/tmux-wizard"
SESSION_PREFIX="wizard"
WIZARD_EVENTS_FILE="$CONFIG_DIR/events.jsonl"
WIZARD_EVENTS_ENABLED="${WIZARD_EVENTS_ENABLED:-true}"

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
DRY_RUN=false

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

tmux_attach_or_switch() {
  local session_name=$1
  [[ -n "$session_name" ]] || die 2 "Session name required"

  if [[ -n "${TMUX:-}" ]]; then
    tmux switch-client -t "$session_name" 2>/dev/null && return 0
    env -u TMUX tmux attach -t "$session_name"
    return $?
  fi

  tmux attach -t "$session_name"
}

is_valid_claude_model() {
  case $1 in
    haiku|sonnet|opus) return 0 ;;
    *) return 1 ;;
  esac
}

validate_model_for_provider() {
  local provider=$1
  local model=$2

  if [[ "$provider" == "claude" ]]; then
    is_valid_claude_model "$model"
  else
    return 0
  fi
}

build_provider_command() {
  local provider=$1
  local model=$2

  case $provider in
    claude) echo "claude --dangerously-skip-permissions --model $model" ;;
    codex) echo "codex --model $model" ;;
    gemini) echo "gemini --yolo --model $model" ;;
    opencode) echo "opencode --model $model" ;;
    *) return 1 ;;
  esac
}

check_provider() {
  local provider=$1

  case $provider in
    claude)
      check_claude
      ;;
    codex)
      command -v codex &>/dev/null || die 3 "Codex CLI not found. Ensure 'codex' is on PATH."
      ;;
    gemini)
      command -v gemini &>/dev/null || die 3 "Gemini CLI not found. Ensure 'gemini' is on PATH."
      ;;
    opencode)
      command -v opencode &>/dev/null || die 3 "OpenCode CLI not found. Ensure 'opencode' is on PATH."
      ;;
    *)
      die 2 "Invalid provider: $provider. Must be claude, codex, gemini, or opencode."
      ;;
  esac
}

# Get current wizard session name (from state file, with tmux fallback)
get_wizard_session() {
  if [[ -n "${WIZARD_SESSION:-}" ]]; then
    if tmux has-session -t "$WIZARD_SESSION" 2>/dev/null; then
      echo "$WIZARD_SESSION"
      return
    fi
  fi

  local config_file="$CONFIG_DIR/current-session.json"
  if [[ -f "$config_file" ]]; then
    local session
    session=$(jq -r '.session // empty' "$config_file" 2>/dev/null)
    # Verify session still exists in tmux
    if [[ -n "$session" ]] && tmux has-session -t "$session" 2>/dev/null; then
      echo "$session"
      return
    fi
  fi
  # Fallback: find first wizard session
  tmux list-sessions -F '#{session_name}' 2>/dev/null | grep "^${SESSION_PREFIX}-" | head -1
}

# Check if wizard session exists
has_wizard_session() {
  [[ -n "$(get_wizard_session)" ]]
}

# Require active wizard session
require_wizard_session() {
  if ! has_wizard_session; then
    if [[ -n "${WIZARD_SESSION:-}" ]]; then
      die 4 "No tmux session found: $WIZARD_SESSION"
    fi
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

  if [[ -z "$pattern" || "$pattern" == "*" ]]; then
    # Default: immediate subdirectories (mindepth 1 excludes base dir)
    find "$base_dir" -mindepth 1 -maxdepth 1 -type d ! -name '.*' | sort
  else
    # Glob pattern
    local expanded=()
    cd "$base_dir" >/dev/null 2>&1 || return 1
    for d in $pattern; do
      [[ -d "$d" ]] && expanded+=("$base_dir/$d")
    done
    printf '%s\n' "${expanded[@]}" | sort
  fi
}

# Interactive TUI directory selector (gum -> fzf fallback)
# Args: full directory paths
# Prints selected full paths, one per line
tui_select_dirs() {
  local dirs=("$@")
  local basenames=()
  local base_to_full=()

  for d in "${dirs[@]}"; do
    basenames+=("$(basename "$d")")
    base_to_full+=("$d")
  done

  local selected_basenames=""

  if command -v gum >/dev/null 2>&1; then
    selected_basenames=$(printf '%s\n' "${basenames[@]}" | \
      gum choose --no-limit --header "Select directories (Space=toggle, Enter=confirm)") || true
  elif command -v fzf >/dev/null 2>&1; then
    selected_basenames=$(printf '%s\n' "${basenames[@]}" | \
      fzf --multi --header "Tab=toggle, Enter=confirm") || true
  else
    die 3 "Interactive mode requires 'gum' or 'fzf'. Install one: brew install gum  OR  brew install fzf"
  fi

  while IFS= read -r name; do
    [[ -z "$name" ]] && continue
    for i in "${!basenames[@]}"; do
      if [[ "${basenames[$i]}" == "$name" ]]; then
        echo "${base_to_full[$i]}"
        break
      fi
    done
  done <<< "$selected_basenames"
}

# Ensure config directory exists
ensure_config_dir() {
  mkdir -p "$CONFIG_DIR" "$RECIPES_DIR"
}

# JSON helpers (used by capture, aggregate)
# Escape string for JSON (fallback when jq not available)
json_escape_string() {
  local s="$1"
  s="${s//\\/\\\\}"      # backslash
  s="${s//\"/\\\"}"      # double quote
  s="${s//$'\n'/\\n}"    # newline
  s="${s//$'\r'/\\r}"    # carriage return
  s="${s//$'\t'/\\t}"    # tab
  printf '%s' "$s"
}

# Build JSON object with dir, status, output fields
build_json_object() {
  local dir="$1"
  local status="$2"
  local output="$3"

  if command -v jq &>/dev/null; then
    jq -n \
      --arg dir "$dir" \
      --arg status "$status" \
      --arg output "$output" \
      '{"dir": $dir, "status": $status, "output": $output}'
  else
    local escaped_output
    escaped_output=$(json_escape_string "$output")
    printf '{"dir": "%s", "status": "%s", "output": "%s"}' "$dir" "$status" "$escaped_output"
  fi
}

# Output JSON array from items
output_json_array() {
  local -n items=$1
  if command -v jq &>/dev/null; then
    printf '%s\n' "${items[@]}" | jq -s '.'
  else
    local first=true
    printf '['
    for item in "${items[@]}"; do
      if [[ "$first" == "true" ]]; then
        first=false
      else
        printf ','
      fi
      printf '%s' "$item"
    done
    printf ']\n'
  fi
}

# Pane status detection (shared by status, wait, broadcast)
# Returns: "idle", "busy", or "exited"
analyze_pane_content() {
  local content=$1

  if echo "$content" | grep -qE '(^>|^\$|^claude>|Human:|You:)'; then
    echo "idle"
  else
    echo "busy"
  fi
}

detect_pane_status() {
  local pane_id=$1

  local pane_pid
  pane_pid=$(tmux display-message -t "$pane_id" -p '#{pane_pid}' 2>/dev/null)

  if ! kill -0 "$pane_pid" 2>/dev/null; then
    echo "exited"
    return
  fi

  local last_lines
  last_lines=$(tmux capture-pane -t "$pane_id" -p -S -5 2>/dev/null | tail -5)

  analyze_pane_content "$last_lines"
}

# Get last meaningful output from pane based on status
# Used by status, monitor commands
get_last_output() {
  local pane_id=$1
  local status=$2
  local max_width=${3:-40}

  local buffer
  buffer=$(tmux capture-pane -t "$pane_id" -p -S -15 2>/dev/null)

  local output=""

  if [[ "$status" == "busy" ]]; then
    # When busy: show last non-empty line (what's happening now)
    output=$(echo "$buffer" | grep -v '^[[:space:]]*$' | tail -1)
  else
    # When idle/exited: skip prompts, find last meaningful output
    output=$(echo "$buffer" | grep -vE '^[[:space:]]*$|^>|^\$|^claude>|Human:|You:' | tail -1)
  fi

  # Truncate with ellipsis if needed
  if [[ ${#output} -gt $max_width ]]; then
    output="${output:0:$((max_width-3))}..."
  fi

  echo "$output"
}

# Update session metadata timestamp (used by resume)
update_session_timestamp() {
  local config_file="$1"
  [[ -f "$config_file" ]] || return 1

  local tmp
  tmp=$(mktemp)
  jq --arg ts "$(date -Iseconds)" '. + {"resumed": $ts}' "$config_file" > "$tmp" 2>/dev/null && mv "$tmp" "$config_file"
}

# Clean up stale session file when tmux session no longer exists
cleanup_stale_session() {
  local config_file="$CONFIG_DIR/current-session.json"
  if [[ ! -f "$config_file" ]]; then
    log_info "No session metadata to clean up."
    return 0
  fi

  local session_name
  session_name=$(jq -r '.session // empty' "$config_file" 2>/dev/null)

  if [[ -n "$session_name" ]] && tmux has-session -t "$session_name" 2>/dev/null; then
    log_warn "Session '$session_name' is still active. Nothing to clean up."
    return 0
  fi

  rm -f "$config_file"
  log_success "Removed stale session metadata${session_name:+ for \"$session_name\"}."
}

# Retry a command with exponential backoff
# Usage: retry_with_backoff <max_retries> <delay> <backoff_factor> <command...>
# Returns: 0 on success, 1 if all retries exhausted
# Emits: pane.operation.retry on each retry, pane.operation.failed if all fail
retry_with_backoff() {
  local max_retries=$1
  local delay=$2
  local backoff_factor=$3
  shift 3

  local attempt=0
  local current_delay="$delay"

  while [[ $attempt -le $max_retries ]]; do
    if "$@"; then
      return 0
    fi

    attempt=$((attempt + 1))
    if [[ $attempt -le $max_retries ]]; then
      emit_event_kv "pane.operation.retry" \
        "attempt" "$attempt" \
        "max_retries" "$max_retries" \
        "delay" "$current_delay" \
        "command" "$1"
      log_verbose "Retry $attempt/$max_retries in ${current_delay}s..."
      sleep "$current_delay"
      current_delay=$(awk "BEGIN {printf \"%.0f\", $current_delay * $backoff_factor}")
    fi
  done

  emit_event_kv "pane.operation.failed" \
    "attempts" "$((max_retries + 1))" \
    "command" "$1"
  log_warn "Operation failed after $((max_retries + 1)) attempts: $1"
  return 1
}

# Run a completion callback command
# Exports SESSION, PANE_COUNT, EXIT_STATUS to the callback env.
# Callback failure is logged but does not affect the caller's exit code.
run_callback() {
  local callback_cmd="$1"
  local session="${2:-}"
  local pane_count="${3:-0}"
  local exit_status="${4:-0}"

  [[ -n "$callback_cmd" ]] || return 0

  log_info "Running completion callback..."
  log_verbose "Callback command: $callback_cmd"

  local cb_exit=0
  SESSION="$session" PANE_COUNT="$pane_count" EXIT_STATUS="$exit_status" \
    bash -c "$callback_cmd" || cb_exit=$?

  if [[ $cb_exit -ne 0 ]]; then
    log_warn "Callback exited with status $cb_exit (non-fatal)"
  else
    log_success "Callback completed successfully"
  fi

  emit_event_kv "callback.executed" \
    "command" "$callback_cmd" \
    "exit_code" "$cb_exit" \
    "session" "$session"

  return 0
}
# shellcheck source=lib/git.sh
source "$SCRIPT_DIR/lib/git.sh"
# shellcheck source=lib/templates.sh
source "$SCRIPT_DIR/lib/templates.sh"
# shellcheck source=lib/events.sh
source "$SCRIPT_DIR/lib/events.sh"
