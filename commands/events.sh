#!/bin/bash
# broadside events - View structured event log

cmd_events_usage() {
  cat <<EOF
${BOLD}broadside events${NC} - View the structured event log

${BOLD}USAGE${NC}
  broadside events [flags]

${BOLD}FLAGS${NC}
  --tail <n>           Show last N events (default: 20)
  --type <type>        Filter by event type
  --since <timestamp>  Show events after ISO 8601 timestamp
  --json               Raw JSONL output (default: formatted)
  --clear              Clear the event log
  -h, --help           Show this help

${BOLD}EVENT TYPES${NC}
  session.created      Broadside session launched
  session.killed       Broadside session killed
  broadcast.sent       Prompt sent to panes
  capture.completed    Pane output captured
  aggregate.completed  Outputs aggregated
  pane.all_idle        All panes became idle
  dispatch.sent        Per-pane prompts dispatched
  pipeline.started     Pipeline started
  pipeline.completed   Pipeline finished

${BOLD}EXAMPLES${NC}
  broadside events                         # Last 20 events
  broadside events --tail 50               # Last 50 events
  broadside events --type broadcast.sent   # Only broadcast events
  broadside events --json                  # Raw JSONL for piping
  broadside events --clear                 # Clear log
EOF
}

cmd_events() {
  local tail_count=20
  local filter_type=""
  local since=""
  local json_output=false
  local clear=false

  while [[ $# -gt 0 ]]; do
    case $1 in
      -h|--help)
        cmd_events_usage
        exit 0
        ;;
      --tail)
        [[ $# -ge 2 ]] || die 2 "Missing value for $1"
        tail_count="$2"
        shift 2
        ;;
      --type)
        [[ $# -ge 2 ]] || die 2 "Missing value for $1"
        filter_type="$2"
        shift 2
        ;;
      --since)
        [[ $# -ge 2 ]] || die 2 "Missing value for $1"
        since="$2"
        shift 2
        ;;
      --json)
        json_output=true
        shift
        ;;
      --clear)
        clear=true
        shift
        ;;
      -*)
        die 2 "Unknown flag: $1. Run 'broadside events --help' for usage."
        ;;
      *)
        shift
        ;;
    esac
  done

  if [[ "$clear" == "true" ]]; then
    if [[ -f "$BROADSIDE_EVENTS_FILE" ]]; then
      rm -f "$BROADSIDE_EVENTS_FILE" "${BROADSIDE_EVENTS_FILE}".{1,2,3}
      log_success "Event log cleared"
    else
      log_info "No event log to clear"
    fi
    return 0
  fi

  if [[ ! -f "$BROADSIDE_EVENTS_FILE" ]]; then
    log_info "No events recorded yet"
    return 0
  fi

  local lines
  lines=$(jq -c --arg t "$filter_type" --arg s "$since" \
    'select(( $t == "" or .type == $t) and ($s == "" or .timestamp >= $s))' \
    "$BROADSIDE_EVENTS_FILE" | tail -n "$tail_count")

  if [[ -z "$lines" ]]; then
    log_info "No matching events"
    return 0
  fi

  # Output
  if [[ "$json_output" == "true" ]]; then
    echo "$lines"
  else
    # Human-readable format
    while IFS= read -r line; do
      [[ -z "$line" ]] && continue
      local ts type session data_str
      ts=$(echo "$line" | jq -r '.timestamp // ""')
      type=$(echo "$line" | jq -r '.type // ""')
      session=$(echo "$line" | jq -r '.session // ""')
      data_str=$(echo "$line" | jq -r '.data // {} | to_entries | map("\(.key)=\(.value)") | join(" ")')
      echo -e "${DIM}${ts}${NC}  ${CYAN}${type}${NC}  ${DIM}${session}${NC}  ${data_str}"
    done <<< "$lines"
  fi
}
