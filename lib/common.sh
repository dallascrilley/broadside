#!/bin/bash
# Common utilities for tmux-wizard
# shellcheck disable=SC2034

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

  if [[ -z "$pattern" ]]; then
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

# Ensure config directory exists
ensure_config_dir() {
  mkdir -p "$CONFIG_DIR" "$RECIPES_DIR"
}

# Git-aware directory detection
# Get directories with changes relative to a base branch
# Usage: get_changed_dirs <base_dir> <base_branch> <depth>
get_changed_dirs_branch() {
  local base_dir="$1"
  local base_branch="${2:-main}"
  local depth="${3:-1}"

  local changed_files
  changed_files=$(git -C "$base_dir" diff --name-only "${base_branch}...HEAD" 2>/dev/null) || return 1

  _files_to_dirs "$base_dir" "$changed_files" "$depth"
}

# Get directories with uncommitted changes
# Usage: get_changed_dirs_uncommitted <base_dir> <depth>
get_changed_dirs_uncommitted() {
  local base_dir="$1"
  local depth="${2:-1}"

  local changed_files
  changed_files=$(git -C "$base_dir" status --porcelain 2>/dev/null | awk '{print $NF}') || return 1

  _files_to_dirs "$base_dir" "$changed_files" "$depth"
}

# Map files to parent directories at given depth, dedup
_files_to_dirs() {
  local base_dir="$1"
  local files="$2"
  local depth="$3"

  local dirs=()
  while IFS= read -r file; do
    [[ -z "$file" ]] && continue
    # Extract directory at specified depth
    local dir_path
    dir_path=$(echo "$file" | cut -d'/' -f1-"$depth")
    local full_path="$base_dir/$dir_path"
    [[ -d "$full_path" ]] && dirs+=("$full_path")
  done <<< "$files"

  # Dedup and sort
  printf '%s\n' "${dirs[@]}" | sort -u
}

# Filter checks for launch command
# Returns 0 if directory has the specified file
check_filter_has_file() {
  local dir=$1
  local file=$2
  [[ -f "$dir/$file" ]]
}

# Returns 0 if directory is a git repo on the specified branch
check_filter_branch() {
  local dir=$1
  local branch=$2
  local current_branch
  current_branch=$(git -C "$dir" branch --show-current 2>/dev/null) || return 1
  [[ "$current_branch" == "$branch" ]]
}

# Apply all filters to a directory (AND logic)
# Returns 0 if directory passes all filters
check_all_filters() {
  local dir=$1
  shift
  local has_files=("$@")

  # Extract branch filters (passed after a sentinel)
  local branches=()
  local in_branches=false
  local files=()

  for arg in "${has_files[@]}"; do
    if [[ "$arg" == "__BRANCHES__" ]]; then
      in_branches=true
      continue
    fi
    if $in_branches; then
      branches+=("$arg")
    else
      files+=("$arg")
    fi
  done

  # Check file filters (AND logic)
  for file in "${files[@]}"; do
    if ! check_filter_has_file "$dir" "$file"; then
      return 1
    fi
  done

  # Check branch filters (OR logic - directory must be on any one of the specified branches)
  if [[ ${#branches[@]} -gt 0 ]]; then
    local branch_match=false
    for branch in "${branches[@]}"; do
      if check_filter_branch "$dir" "$branch"; then
        branch_match=true
        break
      fi
    done
    if ! $branch_match; then
      return 1
    fi
  fi

  return 0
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

# Template expansion for per-pane variable interpolation
# Usage: expand_template "template string" pane_id pane_index
# Replaces: {{dir}}, {{basename}}, {{branch}}, {{index}}
expand_template() {
  local template="$1"
  local pane_id="$2"
  local pane_index="$3"

  # Get pane working directory
  local pane_dir
  pane_dir=$(tmux display-message -t "$pane_id" -p '#{pane_current_path}' 2>/dev/null || echo "")

  local pane_basename
  pane_basename=$(basename "$pane_dir" 2>/dev/null || echo "")

  # Get git branch in pane directory
  local pane_branch
  pane_branch=$(git -C "$pane_dir" branch --show-current 2>/dev/null || echo "")

  # Replace template variables using bash native substitution (safe, no eval)
  local result="$template"
  result="${result//\{\{dir\}\}/${pane_dir}}"
  result="${result//\{\{basename\}\}/${pane_basename}}"
  result="${result//\{\{branch\}\}/${pane_branch}}"
  result="${result//\{\{index\}\}/${pane_index}}"

  printf '%s' "$result"
}

# Send prompt to a single pane (used by template/filter/dispatch modes)
send_to_pane() {
  local pane_id="$1"
  local prompt="$2"
  tmux send-keys -t "$pane_id" "$prompt" Enter
}

# Pane status detection (shared by status, wait, broadcast)
# Returns: "idle", "busy", or "exited"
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

  if echo "$last_lines" | grep -qE '(^>|^\$|^claude>|Human:|You:)'; then
    echo "idle"
  else
    echo "busy"
  fi
}

# Event logging
# Rotate events file if > 10MB
_rotate_events_file() {
  [[ -f "$WIZARD_EVENTS_FILE" ]] || return 0
  local size
  size=$(wc -c < "$WIZARD_EVENTS_FILE" 2>/dev/null | tr -d ' ')
  if [[ "$size" -gt 10485760 ]]; then
    [[ -f "${WIZARD_EVENTS_FILE}.2" ]] && mv "${WIZARD_EVENTS_FILE}.2" "${WIZARD_EVENTS_FILE}.3"
    [[ -f "${WIZARD_EVENTS_FILE}.1" ]] && mv "${WIZARD_EVENTS_FILE}.1" "${WIZARD_EVENTS_FILE}.2"
    mv "$WIZARD_EVENTS_FILE" "${WIZARD_EVENTS_FILE}.1"
  fi
}

# Emit a structured JSON event to the events log
# Usage: emit_event "event.type" key1=val1 key2=val2 ...
emit_event() {
  [[ "$WIZARD_EVENTS_ENABLED" == "true" ]] || return 0

  local event_type="$1"
  shift

  ensure_config_dir
  _rotate_events_file

  local timestamp
  timestamp=$(date -Iseconds 2>/dev/null || date +%Y-%m-%dT%H:%M:%S%z)

  local session
  session=$(get_wizard_session 2>/dev/null || echo "")

  if command -v jq &>/dev/null; then
    local jq_args=()
    jq_args+=(--arg ts "$timestamp")
    jq_args+=(--arg type "$event_type")
    jq_args+=(--arg session "${session:-none}")
    local data_expr="{"
    local first=true
    for kv in "$@"; do
      local key="${kv%%=*}"
      local val="${kv#*=}"
      jq_args+=(--arg "d_${key}" "$val")
      if [[ "$first" == "true" ]]; then
        first=false
      else
        data_expr+=","
      fi
      data_expr+="\"${key}\":\$d_${key}"
    done
    data_expr+="}"
    jq -n -c "${jq_args[@]}" \
      "{timestamp:\$ts,type:\$type,session:\$session,data:${data_expr}}" \
      >> "$WIZARD_EVENTS_FILE" 2>/dev/null
  else
    local data="{"
    local first=true
    for kv in "$@"; do
      local key="${kv%%=*}"
      local val="${kv#*=}"
      local escaped_val
      escaped_val=$(json_escape_string "$val")
      if [[ "$first" == "true" ]]; then
        first=false
      else
        data+=","
      fi
      data+="\"${key}\":\"${escaped_val}\""
    done
    data+="}"
    local escaped_session
    escaped_session=$(json_escape_string "${session:-none}")
    printf '{"timestamp":"%s","type":"%s","session":"%s","data":%s}\n' \
      "$timestamp" "$event_type" "$escaped_session" "$data" \
      >> "$WIZARD_EVENTS_FILE" 2>/dev/null
  fi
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
