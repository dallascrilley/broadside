#!/bin/bash
# broadside monitor - Live TUI dashboard for broadside panes

cmd_monitor_usage() {
  cat <<EOF
${BOLD}broadside monitor${NC} - Live dashboard showing all broadside panes

${BOLD}USAGE${NC}
  broadside monitor [flags]

${BOLD}FLAGS${NC}
  -i, --interval SEC   Refresh interval in seconds (default: 1)
  -h, --help           Show this help

${BOLD}COLUMNS${NC}
  ID         Pane index (0, 1, 2...)
  Directory  Target directory name
  Status     ${GREEN}Idle${NC} / ${YELLOW}Running${NC} / ${RED}Exited${NC}
  Last Output  Most recent output line

${BOLD}EXAMPLES${NC}
  broadside monitor           # Start dashboard with 1s refresh
  broadside monitor -i 2      # Refresh every 2 seconds

Press Ctrl+C to exit.
EOF
}

# detect_pane_status and get_last_output are defined in lib/common.sh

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
  echo -e "${BOLD}broadside Monitor${NC} - ${DIM}$session${NC}"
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
    last_output=$(get_last_output "$pane_id" "$status" "$output_width")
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
        die 2 "Unknown flag: $1. Run 'broadside monitor --help' for usage."
        ;;
      *)
        shift
        ;;
    esac
  done

  require_broadside_session
  local session
  session=$(get_broadside_session)

  # Clean exit on Ctrl+C
  trap 'echo ""; log_info "Monitor stopped"; exit 0' INT TERM

  # Main loop
  while true; do
    clear
    render_dashboard "$session"
    sleep "$interval"
  done
}
