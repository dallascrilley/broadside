#!/bin/bash
# broadside status - Show pane status

cmd_status_usage() {
  cat <<EOF
${BOLD}broadside status${NC} - Show status of all panes

${BOLD}USAGE${NC}
  broadside status [flags]

${BOLD}FLAGS${NC}
  -w, --watch          Continuous updates (every 1s)
  --json               Output as JSON
  -h, --help           Show this help

${BOLD}EXAMPLES${NC}
  broadside status              # Show current status
  broadside status --watch      # Live updates
  broadside status --json       # Machine-readable output

${BOLD}STATUS INDICATORS${NC}
  ${GREEN}●${NC} idle     Pane is waiting for input
  ${YELLOW}●${NC} busy     Provider is processing
  ${RED}●${NC} exited   Process has exited

${BOLD}EXIT CODES${NC}
  0  All panes are idle (also the exit code whenever --json is used)
  1  At least one pane is busy (text mode only)

  This makes status usable in a conditional:
    broadside status >/dev/null && echo "fleet is idle"
EOF
}

# detect_pane_status and get_last_output are defined in lib/common.sh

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
        die 2 "Unknown flag: $1. Run 'broadside status --help' for usage."
        ;;
      *)
        shift
        ;;
    esac
  done

  require_broadside_session
  local session
  session=$(get_broadside_session)

  show_status() {
    local panes
    panes=$(tmux list-panes -t "$session" -F '#{pane_id}|#{pane_current_path}|#{pane_pid}')

    local total=0
    local idle=0
    local busy=0
    local exited=0

    local json_pane_items=()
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
      status=$(detect_pane_status "$pane_id")

      local last_output
      last_output=$(get_last_output "$pane_id" "$status")

      total=$((total + 1))
      case $status in
        idle) idle=$((idle + 1)); status_icon="${GREEN}● idle${NC}" ;;
        busy) busy=$((busy + 1)); status_icon="${YELLOW}● busy${NC}" ;;
        exited) exited=$((exited + 1)); status_icon="${RED}● exited${NC}" ;;
      esac

      if [[ "$json_output" == "true" ]]; then
        json_pane_items+=("$(jq -n -c \
          --arg pane_id "$pane_id" \
          --arg directory "$dir_name" \
          --arg path "$pane_path" \
          --arg status "$status" \
          --argjson pid "$pane_pid" \
          --arg last_output "$last_output" \
          '{pane_id:$pane_id,directory:$directory,path:$path,status:$status,pid:$pid,last_output:$last_output}')")
      else
        buffer+="  $(printf '%-20s' "$dir_name") $status_icon    $last_output\n"
      fi
    done <<< "$panes"

    if [[ "$json_output" == "true" ]]; then
      local panes_json
      panes_json=$(printf '%s\n' "${json_pane_items[@]+"${json_pane_items[@]}"}" | jq -s '.')
      jq -n -c \
        --arg session "$session" \
        --argjson total "$total" \
        --argjson idle "$idle" \
        --argjson busy "$busy" \
        --argjson exited "$exited" \
        --argjson panes "$panes_json" \
        '{session:$session,total:$total,idle:$idle,busy:$busy,exited:$exited,panes:$panes}'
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
