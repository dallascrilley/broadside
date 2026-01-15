#!/bin/bash
# wizard status - Show pane status

cmd_status_usage() {
  cat <<EOF
${BOLD}wizard status${NC} - Show status of all panes

${BOLD}USAGE${NC}
  wizard status [flags]

${BOLD}FLAGS${NC}
  -w, --watch          Continuous updates (every 1s)
  --json               Output as JSON
  -h, --help           Show this help

${BOLD}EXAMPLES${NC}
  wizard status              # Show current status
  wizard status --watch      # Live updates
  wizard status --json       # Machine-readable output

${BOLD}STATUS INDICATORS${NC}
  ${GREEN}●${NC} idle     Pane is waiting for input
  ${YELLOW}●${NC} busy     Provider is processing
  ${RED}●${NC} exited   Process has exited
EOF
}

# Detect if pane is busy (has recent activity)
detect_pane_status() {
  local pane_id=$1
  local session=$2

  # Get pane info
  local pane_info
  pane_info=$(tmux display-message -t "$pane_id" -p '#{pane_pid}|#{pane_current_command}')

  local pane_pid _
  IFS='|' read -r pane_pid _ <<< "$pane_info"

  # Check if process is still running
  if ! kill -0 "$pane_pid" 2>/dev/null; then
    echo "exited"
    return
  fi

  # Check pane content for Claude's idle state indicators
  # Claude CLI shows a prompt when idle
  local last_lines
  last_lines=$(tmux capture-pane -t "$pane_id" -p -S -5 2>/dev/null | tail -5)

  # If we see the Claude prompt or ">" at end, it's likely idle
  if echo "$last_lines" | grep -qE '(^>|^\$|^claude>|Human:|You:)'; then
    echo "idle"
  else
    # Default to busy if we can't tell
    echo "busy"
  fi
}

# Get last meaningful output from pane based on status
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

cmd_status() {
  local watch=false
  local json_output=false

  # Parse flags
  while [[ $# -gt 0 ]]; do
    case $1 in
      -h|--help)
        cmd_status_usage
        exit 0
        ;;
      -w|--watch)
        watch=true
        shift
        ;;
      --json)
        json_output=true
        shift
        ;;
      -*)
        die 2 "Unknown flag: $1. Run 'wizard status --help' for usage."
        ;;
      *)
        shift
        ;;
    esac
  done

  require_wizard_session
  local session
  session=$(get_wizard_session)

  show_status() {
    local panes
    panes=$(tmux list-panes -t "$session" -F '#{pane_id}|#{pane_current_path}|#{pane_pid}')

    local total=0
    local idle=0
    local busy=0
    local exited=0

    local json_panes="["
    local first=true
    local buffer=""

    if [[ "$json_output" != "true" ]]; then
      buffer+="${BOLD}Session:${NC} $session\n\n"
      buffer+="  $(printf '%-20s %-12s %s' 'DIRECTORY' 'STATUS' 'LAST OUTPUT')\n"
      buffer+="  ────────────────────────────────────────────────────────────────────\n"
    fi

    while IFS='|' read -r pane_id pane_path pane_pid; do
      local dir_name
      dir_name=$(basename "$pane_path")

      local status
      status=$(detect_pane_status "$pane_id" "$session")

      local last_output
      last_output=$(get_last_output "$pane_id" "$status")

      ((total++))
      case $status in
        idle) ((idle++)); status_icon="${GREEN}● idle${NC}" ;;
        busy) ((busy++)); status_icon="${YELLOW}● busy${NC}" ;;
        exited) ((exited++)); status_icon="${RED}● exited${NC}" ;;
      esac

      if [[ "$json_output" == "true" ]]; then
        [[ "$first" != "true" ]] && json_panes+=","
        first=false
        local escaped_output
        escaped_output=$(json_escape_string "$last_output")
        json_panes+="{\"pane_id\":\"$pane_id\",\"directory\":\"$dir_name\",\"path\":\"$pane_path\",\"status\":\"$status\",\"pid\":$pane_pid,\"last_output\":\"$escaped_output\"}"
      else
        buffer+="  $(printf '%-20s' "$dir_name") $status_icon    $last_output\n"
      fi
    done <<< "$panes"

    json_panes+="]"

    if [[ "$json_output" == "true" ]]; then
      echo "{\"session\":\"$session\",\"total\":$total,\"idle\":$idle,\"busy\":$busy,\"exited\":$exited,\"panes\":$json_panes}"
    else
      buffer+="\n  ${DIM}Total:${NC} $total  ${GREEN}Idle:${NC} $idle  ${YELLOW}Busy:${NC} $busy  ${RED}Exited:${NC} $exited"

      # Single atomic output (flicker-free in watch mode)
      if [[ "$watch" == "true" ]]; then
        printf '\033[H\033[J'
      fi
      echo -e "$buffer"

      # Return exit code based on status
      if [[ $busy -gt 0 ]]; then
        return 1
      fi
    fi
  }

  if [[ "$watch" == "true" ]]; then
    # Hide cursor during watch mode
    printf '\033[?25l'
    # Restore cursor on exit
    trap 'printf "\033[?25h"; exit 0' INT TERM
    while true; do
      show_status
      sleep 1
    done
  else
    show_status
  fi
}
