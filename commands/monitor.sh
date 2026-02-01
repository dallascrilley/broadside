#!/bin/bash
# wizard monitor - Live TUI dashboard for wizard panes

cmd_monitor_usage() {
  cat <<EOF
${BOLD}wizard monitor${NC} - Live dashboard showing all wizard panes

${BOLD}USAGE${NC}
  wizard monitor [flags]

${BOLD}FLAGS${NC}
  -i, --interval SEC   Refresh interval in seconds (default: 1)
  -h, --help           Show this help

${BOLD}COLUMNS${NC}
  ID         Pane index (0, 1, 2...)
  Directory  Target directory name
  Status     ${GREEN}Idle${NC} / ${YELLOW}Running${NC} / ${RED}Exited${NC}
  Last Output  Most recent output line

${BOLD}EXAMPLES${NC}
  wizard monitor           # Start dashboard with 1s refresh
  wizard monitor -i 2      # Refresh every 2 seconds

Press Ctrl+C to exit.
EOF
}

# Get last non-empty, non-prompt line from pane
get_last_output() {
  local pane_id=$1
  local lines
  lines=$(tmux capture-pane -t "$pane_id" -p 2>/dev/null | grep -v '^$' | tail -5)

  # Filter out prompt lines and get the last meaningful output
  local last_line
  last_line=$(echo "$lines" | grep -vE '(^>|^\$|^claude>|Human:|You:|\[wizard\])' | tail -1)

  # If nothing found, just get the last non-empty line
  if [[ -z "$last_line" ]]; then
    last_line=$(echo "$lines" | tail -1)
  fi

  echo "$last_line"
}

# Detect pane status (reused from status.sh pattern)
detect_pane_status() {
  local pane_id=$1

  # Get pane info
  local pane_pid
  pane_pid=$(tmux display-message -t "$pane_id" -p '#{pane_pid}' 2>/dev/null)

  # Check if process is still running
  if ! kill -0 "$pane_pid" 2>/dev/null; then
    echo "exited"
    return
  fi

  # Check pane content for idle indicators
  local last_lines
  last_lines=$(tmux capture-pane -t "$pane_id" -p -S -5 2>/dev/null | tail -5)

  if echo "$last_lines" | grep -qE '(^>|^\$|^claude>|Human:|You:)'; then
    echo "idle"
  else
    echo "busy"
  fi
}

# Truncate string to max length with ellipsis
truncate() {
  local str=$1
  local max=$2
  if [[ ${#str} -gt $max ]]; then
    echo "${str:0:$((max-3))}..."
  else
    echo "$str"
  fi
}

# Render the dashboard table
render_dashboard() {
  local session=$1

  # Get terminal width
  local term_width
  term_width=$(tput cols 2>/dev/null || echo 80)
  local output_width=$((term_width - 45))  # Reserve space for other columns
  [[ $output_width -lt 20 ]] && output_width=20

  # Header
  echo -e "${BOLD}tmux-wizard Monitor${NC} - ${DIM}$session${NC}"
  echo -e "${DIM}Press Ctrl+C to exit${NC}"
  echo ""

  # Table header
  printf "  ${BOLD}%-4s %-20s %-10s %s${NC}\n" "ID" "DIRECTORY" "STATUS" "LAST OUTPUT"
  echo -e "  ${DIM}──────────────────────────────────────────────────────────────────────────${NC}"

  # Get pane list
  local panes
  panes=$(tmux list-panes -t "$session" -F '#{pane_index}|#{pane_id}|#{pane_current_path}')

  local total=0 idle=0 busy=0 exited=0

  while IFS='|' read -r pane_index pane_id pane_path; do
    local dir_name
    dir_name=$(basename "$pane_path")

    local status
    status=$(detect_pane_status "$pane_id")

    local status_display
    case $status in
      idle)
        status_display="${GREEN}Idle${NC}"
        idle=$((idle + 1))
        ;;
      busy)
        status_display="${YELLOW}Running${NC}"
        busy=$((busy + 1))
        ;;
      exited)
        status_display="${RED}Exited${NC}"
        exited=$((exited + 1))
        ;;
    esac
    total=$((total + 1))

    local last_output
    last_output=$(get_last_output "$pane_id")
    last_output=$(truncate "$last_output" "$output_width")
    # Escape special chars for printf
    last_output="${last_output//\\/\\\\}"
    last_output="${last_output//%/%%}"

    printf "  %-4s %-20s " "$pane_index" "$(truncate "$dir_name" 18)"
    echo -e "$status_display     ${DIM}$last_output${NC}"
  done <<< "$panes"

  # Summary footer
  echo ""
  echo -e "  ${DIM}Total:${NC} $total  ${GREEN}Idle:${NC} $idle  ${YELLOW}Running:${NC} $busy  ${RED}Exited:${NC} $exited"
}

cmd_monitor() {
  local interval=1

  # Parse flags
  while [[ $# -gt 0 ]]; do
    case $1 in
      -h|--help)
        cmd_monitor_usage
        exit 0
        ;;
      -i|--interval)
        [[ -z "${2:-}" ]] && die 2 "Missing value for --interval"
        interval=$2
        shift 2
        ;;
      -*)
        die 2 "Unknown flag: $1. Run 'wizard monitor --help' for usage."
        ;;
      *)
        shift
        ;;
    esac
  done

  require_wizard_session
  local session
  session=$(get_wizard_session)

  # Clean exit on Ctrl+C
  trap 'echo ""; log_info "Monitor stopped"; exit 0' INT TERM

  # Main loop
  while true; do
    clear
    render_dashboard "$session"
    sleep "$interval"
  done
}
