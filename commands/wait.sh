#!/bin/bash
# wizard wait - Block until all panes are idle

cmd_wait_usage() {
  cat <<EOF
${BOLD}wizard wait${NC} - Block until all Claude panes are idle

${BOLD}USAGE${NC}
  wizard wait [flags]

${BOLD}FLAGS${NC}
  -t, --timeout <sec>  Timeout in seconds (default: 0 = no timeout)
  --poll <sec>         Poll interval in seconds (default: 3)
  -h, --help           Show this help

${BOLD}EXIT CODES${NC}
  0    All panes are idle
  5    Timeout reached while panes still busy

${BOLD}EXAMPLES${NC}
  wizard wait                        # Wait indefinitely
  wizard wait --timeout 300          # Wait up to 5 minutes
  wizard wait && wizard capture      # Wait then capture

${BOLD}SCRIPTING${NC}
  Use in scripts to synchronize after broadcast:

    wizard launch --model haiku
    wizard broadcast "Generate README"
    wizard wait --timeout 600
    wizard capture
    wizard aggregate --format summary
EOF
}

# Import status detection from status.sh
detect_pane_status_wait() {
  local pane_id=$1

  # Get pane info
  local pane_pid
  pane_pid=$(tmux display-message -t "$pane_id" -p '#{pane_pid}')

  # Check if process is still running
  if ! kill -0 "$pane_pid" 2>/dev/null; then
    echo "exited"
    return
  fi

  # Check pane content
  local last_lines
  last_lines=$(tmux capture-pane -t "$pane_id" -p -S -5 2>/dev/null | tail -5)

  if echo "$last_lines" | grep -qE '(^>|^\$|^claude>|Human:|You:)'; then
    echo "idle"
  else
    echo "busy"
  fi
}

cmd_wait() {
  local timeout=0
  local poll_interval=3

  # Parse flags
  while [[ $# -gt 0 ]]; do
    case $1 in
      -h|--help)
        cmd_wait_usage
        exit 0
        ;;
      -t|--timeout)
        timeout="$2"
        shift 2
        ;;
      --poll)
        poll_interval="$2"
        shift 2
        ;;
      -*)
        die 2 "Unknown flag: $1. Run 'wizard wait --help' for usage."
        ;;
      *)
        shift
        ;;
    esac
  done

  require_wizard_session
  local session
  session=$(get_wizard_session)

  local start_time
  start_time=$(date +%s)

  log_info "Waiting for panes to become idle..."

  local spinner_chars='⠋⠙⠹⠸⠼⠴⠦⠧⠇⠏'
  local spinner_idx=0

  while true; do
    # Check timeout
    if [[ $timeout -gt 0 ]]; then
      local elapsed
      elapsed=$(($(date +%s) - start_time))
      if [[ $elapsed -ge $timeout ]]; then
        echo ""
        die 5 "Timeout after ${timeout}s - some panes still busy"
      fi
    fi

    # Count busy panes
    local busy_count=0
    local total_count=0
    local pane_ids
    pane_ids=$(tmux list-panes -t "$session" -F '#{pane_id}')

    while read -r pane_id; do
      ((total_count++))
      local status
      status=$(detect_pane_status_wait "$pane_id")
      if [[ "$status" == "busy" ]]; then
        ((busy_count++))
      fi
    done <<< "$pane_ids"

    # Show progress
    if [[ -t 1 ]]; then
      local spinner_char="${spinner_chars:$spinner_idx:1}"
      spinner_idx=$(( (spinner_idx + 1) % ${#spinner_chars} ))

      local elapsed=$(($(date +%s) - start_time))
      printf "\r  %s Waiting... %d/%d idle (%ds elapsed)  " \
        "$spinner_char" "$((total_count - busy_count))" "$total_count" "$elapsed"
    fi

    # Check if all idle
    if [[ $busy_count -eq 0 ]]; then
      echo ""
      local total_elapsed=$(($(date +%s) - start_time))
      emit_event "pane.all_idle" "panes=$total_count" "elapsed=${total_elapsed}s"
      log_success "All $total_count panes idle"
      exit 0
    fi

    sleep "$poll_interval"
  done
}
