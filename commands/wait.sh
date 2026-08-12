#!/bin/bash
# broadside wait - Block until all panes are idle

cmd_wait_usage() {
  cat <<EOF
${BOLD}broadside wait${NC} - Block until all Claude panes are idle

${BOLD}USAGE${NC}
  broadside wait [flags]

${BOLD}FLAGS${NC}
  -t, --timeout <sec>  Timeout in seconds (default: 0 = no timeout)
  --poll <sec>         Poll interval in seconds (default: 3)
  --on-complete <cmd>  Run shell command after all panes go idle
  --error-pattern <p>  Regex pattern to escalate on (repeatable)
  -h, --help           Show this help

${BOLD}EXIT CODES${NC}
  0    All panes are idle
  5    Timeout reached while panes still busy

${BOLD}EXAMPLES${NC}
  broadside wait                        # Wait indefinitely
  broadside wait --timeout 300          # Wait up to 5 minutes
  broadside wait && broadside capture      # Wait then capture
  broadside wait --on-complete "echo done"  # Run callback when idle

${BOLD}SCRIPTING${NC}
  Use in scripts to synchronize after broadcast:

    broadside launch --model haiku
    broadside broadcast "Generate README"
    broadside wait --timeout 600
    broadside capture
    broadside aggregate --format summary
EOF
}

# detect_pane_status is defined in lib/common.sh

cmd_wait() {
  local timeout=0
  local poll_interval=3
  local on_complete="${BROADSIDE_ON_COMPLETE:-}"
  local error_patterns=()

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
      --error-pattern)
        [[ $# -ge 2 ]] || die 2 "Missing value for $1"
        error_patterns+=("$2")
        shift 2
        ;;
      -*)
        die 2 "Unknown flag: $1. Run 'broadside wait --help' for usage."
        ;;
      *)
        shift
        ;;
    esac
  done

  require_broadside_session
  local session
  session=$(get_broadside_session)

  local start_time
  start_time=$(date +%s)
  local session_start
  session_start=$(metrics_get_session_start "$session")
  if [[ -z "$session_start" ]]; then
    metrics_record_session_start "$session" "0"
    session_start=$(metrics_get_session_start "$session")
  fi
  local session_start_epoch
  session_start_epoch=$(date -j -f "%Y-%m-%dT%H:%M:%SZ" "$session_start" +%s 2>/dev/null || date -d "$session_start" +%s 2>/dev/null || echo "$start_time")

  if [[ ${#error_patterns[@]} -eq 0 && -n "${BROADSIDE_ERROR_PATTERNS:-}" ]]; then
    error_patterns+=("${BROADSIDE_ERROR_PATTERNS}")
  fi
  local error_regex=""
  if [[ ${#error_patterns[@]} -gt 0 ]]; then
    local joined=""
    local pattern
    for pattern in "${error_patterns[@]+"${error_patterns[@]}"}"; do
      if [[ -z "$joined" ]]; then
        joined="$pattern"
      else
        joined="$joined|$pattern"
      fi
    done
    error_regex="$joined"
  fi

  local escalated_panes="|"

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
      elif [[ "$status" == "idle" ]]; then
        if ! metrics_has_pane_idle "$session" "$pane_id"; then
          local now
          now=$(date +%s)
          local elapsed
          elapsed=$((now - session_start_epoch))
          metrics_record_pane_idle "$session" "$pane_id" "$elapsed"
        fi
      fi

      if [[ -n "$error_regex" && "$escalated_panes" != *"|$pane_id|"* ]]; then
        local pane_output
        pane_output=$(tmux capture-pane -t "$pane_id" -p -S -50 2>/dev/null || true)
        if echo "$pane_output" | grep -Eiq "$error_regex"; then
          local pane_path
          pane_path=$(tmux display-message -t "$pane_id" -p '#{pane_current_path}' 2>/dev/null || echo "")
          local match_line
          match_line=$(echo "$pane_output" | grep -Eim 1 "$error_regex" || true)
          local file
          file=$(escalations_write "$session" "$pane_id" "$pane_path" "$match_line" "$pane_output")
          escalated_panes="${escalated_panes}${pane_id}|"
          echo ""
          log_error "Escalation detected in pane $pane_id. Saved: $file"
          escalations_notify "broadside escalation" "Pane $pane_id in $pane_path"
        fi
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
      metrics_record_session_total "$session" "$total_elapsed"
      log_success "All $total_count panes idle"
      if [[ -n "$on_complete" ]]; then
        run_callback "$on_complete" "$session" "$total_count" "0"
      fi
      exit 0
    fi

    sleep "$poll_interval"
  done
}
