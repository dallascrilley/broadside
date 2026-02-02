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
  --on-complete <cmd>  Run shell command after all panes go idle
  -h, --help           Show this help

${BOLD}EXIT CODES${NC}
  0    All panes are idle
  5    Timeout reached while panes still busy

${BOLD}EXAMPLES${NC}
  wizard wait                        # Wait indefinitely
  wizard wait --timeout 300          # Wait up to 5 minutes
  wizard wait && wizard capture      # Wait then capture
  wizard wait --on-complete "echo done"  # Run callback when idle

${BOLD}SCRIPTING${NC}
  Use in scripts to synchronize after broadcast:

    wizard launch --model haiku
    wizard broadcast "Generate README"
    wizard wait --timeout 600
    wizard capture
    wizard aggregate --format summary
EOF
}

# detect_pane_status is defined in lib/common.sh

cmd_wait() {
  local timeout=0
  local poll_interval=3
  local on_complete="${WIZARD_ON_COMPLETE:-}"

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
      --on-complete)
        [[ $# -ge 2 ]] || die 2 "Missing value for $1"
        on_complete="$2"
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
      total_count=$((total_count + 1))
      local status
      status=$(detect_pane_status "$pane_id")
      if [[ "$status" == "busy" ]]; then
        busy_count=$((busy_count + 1))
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
      emit_event_kv "pane.all_idle" "panes" "$total_count" "elapsed" "${total_elapsed}s"
      log_success "All $total_count panes idle"
      if [[ -n "$on_complete" ]]; then
        run_callback "$on_complete" "$session" "$total_count" "0"
      fi
      exit 0
    fi

    sleep "$poll_interval"
  done
}
