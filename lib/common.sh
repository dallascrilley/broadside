#!/bin/bash
# Common utilities for broadside
# shellcheck disable=SC2034

# Resolve script root directory if not set
if [[ -z "${SCRIPT_DIR:-}" ]]; then
  SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)"
fi

# Version
export BROADSIDE_VERSION="1.0.0"

# Defaults (exported for subcommands)
export DEFAULT_MODEL="${BROADSIDE_MODEL:-haiku}"
export DEFAULT_PROVIDER="${BROADSIDE_PROVIDER:-claude}"
export DEFAULT_MAX_PANES="${BROADSIDE_MAX_PANES:-8}"
RECIPES_DIR="${BROADSIDE_RECIPES_DIR:-$HOME/.config/broadside/recipes}"
CONFIG_DIR="${HOME}/.config/broadside"
MESSAGE_BUS_DIR="${CONFIG_DIR}/message-bus"
METRICS_FILE="${CONFIG_DIR}/metrics.json"
ESCALATIONS_DIR="${CONFIG_DIR}/escalations"
PIPELINE_STATUS_FILE="${CONFIG_DIR}/pipeline-status.json"
SESSION_PREFIX="broadside"
BROADSIDE_EVENTS_FILE="$CONFIG_DIR/events.jsonl"
BROADSIDE_EVENTS_ENABLED="${BROADSIDE_EVENTS_ENABLED:-true}"

# UI: colors, logging, die()
# shellcheck source=lib/ui.sh
source "$SCRIPT_DIR/lib/ui.sh"

# Check dependencies
check_tmux() {
  if ! command -v tmux &>/dev/null; then
    die 1 "tmux not found. Install with: brew install tmux"
  fi
}

check_jq() {
  if ! command -v jq &>/dev/null; then
    die 1 "jq not found. Install with: brew install jq"
  fi
}

# Provider system (check_provider, build_provider_command, validate_model_for_provider)
# shellcheck source=lib/providers/base.sh
source "$SCRIPT_DIR/lib/providers/base.sh"

# Metrics helpers
# shellcheck source=lib/metrics.sh
source "$SCRIPT_DIR/lib/metrics.sh"

# Escalations helpers
# shellcheck source=lib/escalations.sh
source "$SCRIPT_DIR/lib/escalations.sh"

# Pipeline status helpers
# shellcheck source=lib/pipeline_status.sh
source "$SCRIPT_DIR/lib/pipeline_status.sh"

# Backward-compat alias used by broadside main for aggregate command
check_claude() { provider_claude_check; }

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

# Get current broadside session name (from state file, with tmux fallback)
get_broadside_session() {
  if [[ -n "${BROADSIDE_SESSION:-}" ]]; then
    if tmux has-session -t "$BROADSIDE_SESSION" 2>/dev/null; then
      echo "$BROADSIDE_SESSION"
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
  # Fallback: find first broadside session
  tmux list-sessions -F '#{session_name}' 2>/dev/null | grep "^${SESSION_PREFIX}-" | head -1
}

# Check if broadside session exists
has_broadside_session() {
  [[ -n "$(get_broadside_session)" ]]
}

# Require active broadside session
require_broadside_session() {
  if ! has_broadside_session; then
    if [[ -n "${BROADSIDE_SESSION:-}" ]]; then
      die 4 "No tmux session found: $BROADSIDE_SESSION"
    fi
    die 4 "No broadside session active. Run 'broadside launch' first."
  fi
}

# Get pane info as JSON-like format
get_pane_info() {
  local session=$1
  tmux list-panes -t "$session" -F '#{pane_id}|#{pane_current_path}|#{pane_active}|#{pane_pid}'
}

# Directories broadside itself creates in the launch root. They are artifacts,
# not projects, so enumeration must skip them - otherwise `capture` followed by
# `launch` in the same directory spawns a pane for ./broadside-output.
# Override with BROADSIDE_EXCLUDE_DIRS (space-separated basenames).
BROADSIDE_DEFAULT_EXCLUDE_DIRS="broadside-output"

# Is this directory a broadside artifact rather than a project?
# Usage: is_excluded_dir <path>
is_excluded_dir() {
  local name
  name=$(basename "$1")
  # Dotfile directories are never projects.
  case "$name" in
    .*) return 0 ;;
  esac
  local excluded
  for excluded in ${BROADSIDE_EXCLUDE_DIRS:-$BROADSIDE_DEFAULT_EXCLUDE_DIRS}; do
    [[ "$name" == "$excluded" ]] && return 0
  done
  return 1
}

# Expand glob patterns to directories
expand_pattern() {
  local base_dir=$1
  local pattern=$2
  local candidates=()
  local d

  if [[ -z "$pattern" || "$pattern" == "*" ]]; then
    # Default: immediate subdirectories (mindepth 1 excludes base dir)
    while IFS= read -r d; do
      [[ -n "$d" ]] && candidates+=("$d")
    done < <(find "$base_dir" -mindepth 1 -maxdepth 1 -type d ! -name '.*')
  else
    # Glob pattern
    cd "$base_dir" >/dev/null 2>&1 || return 1
    for d in $pattern; do
      [[ -d "$d" ]] && candidates+=("$base_dir/$d")
    done
  fi

  local kept=()
  for d in "${candidates[@]+"${candidates[@]}"}"; do
    is_excluded_dir "$d" || kept+=("$d")
  done

  printf '%s\n' "${kept[@]+"${kept[@]}"}" | sort
}

# Interactive TUI directory selector (gum -> fzf fallback)
# Args: full directory paths
# Prints selected full paths, one per line
tui_select_dirs() {
  local dirs=("$@")
  local labels=()

  # Build unique display labels for each directory.
  # Start with basenames; if any collide, extend with parent path segments
  # until every label is unique.
  _build_unique_labels() {
    local depth=$1
    labels=()
    for d in "${dirs[@]}"; do
      # Extract last N path components as label
      local label
      label=$(echo "$d" | rev | cut -d'/' -f1-"$depth" | rev)
      labels+=("$label")
    done
  }

  _has_duplicate_labels() {
    local count unique_count
    count=${#labels[@]}
    unique_count=$(printf '%s\n' "${labels[@]+"${labels[@]}"}" | sort -u | wc -l | tr -d ' ')
    [[ "$unique_count" -lt "$count" ]]
  }

  local depth=1
  _build_unique_labels "$depth"
  while _has_duplicate_labels && [[ $depth -lt 5 ]]; do
    depth=$((depth + 1))
    _build_unique_labels "$depth"
  done

  local selected_labels=""

  if command -v gum >/dev/null 2>&1; then
    selected_labels=$(printf '%s\n' "${labels[@]+"${labels[@]}"}" | \
      gum choose --no-limit --header "Select directories (Space=toggle, Enter=confirm)") || true
  elif command -v fzf >/dev/null 2>&1; then
    selected_labels=$(printf '%s\n' "${labels[@]+"${labels[@]}"}" | \
      fzf --multi --header "Tab=toggle, Enter=confirm") || true
  else
    die 3 "Interactive mode requires 'gum' or 'fzf'. Install one: brew install gum  OR  brew install fzf"
  fi

  while IFS= read -r selected; do
    [[ -z "$selected" ]] && continue
    for i in "${!labels[@]}"; do
      if [[ "${labels[$i]}" == "$selected" ]]; then
        echo "${dirs[$i]}"
        break
      fi
    done
  done <<< "$selected_labels"
}

# Ensure config directory exists
ensure_config_dir() {
  mkdir -p "$CONFIG_DIR" "$RECIPES_DIR"
}

# JSON helpers (used by capture, aggregate) — requires jq
build_json_object() {
  local dir="$1"
  local status="$2"
  local output="$3"

  jq -n \
    --arg dir "$dir" \
    --arg status "$status" \
    --arg output "$output" \
    '{"dir": $dir, "status": $status, "output": $output}'
}

# Bash 3.x compatible - no namerefs. Callers expand the array themselves:
#   output_json_array "${json_items[@]}"
# With zero items this emits an empty JSON array.
output_json_array() {
  if [[ $# -eq 0 ]]; then
    echo '[]'
    return 0
  fi
  printf '%s\n' "$@" | jq -s '.'
}

# Pane status detection (shared by status, wait, broadcast)
# Configurable idle-prompt regex — override BROADSIDE_IDLE_PATTERNS to extend
BROADSIDE_IDLE_PATTERNS="${BROADSIDE_IDLE_PATTERNS:-(^>|^\\\$|^claude>|^codex>|^gemini>|^opencode>|Human:|You:|╭──|❯)}"

# Returns: "idle", "busy", or "exited"
analyze_pane_content() {
  local content=$1

  if echo "$content" | grep -qE "$BROADSIDE_IDLE_PATTERNS"; then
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
    output=$(echo "$buffer" | grep -vE "^[[:space:]]*\$|${BROADSIDE_IDLE_PATTERNS}" | tail -1)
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
