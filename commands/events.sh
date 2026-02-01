#!/bin/bash
# wizard events - View structured event log

cmd_events_usage() {
  cat <<EOF
${BOLD}wizard events${NC} - View the structured event log

${BOLD}USAGE${NC}
  wizard events [flags]

${BOLD}FLAGS${NC}
  --tail <n>           Show last N events (default: 20)
  --type <type>        Filter by event type
  --since <timestamp>  Show events after ISO 8601 timestamp
  --json               Raw JSONL output (default: formatted)
  --clear              Clear the event log
  -h, --help           Show this help

${BOLD}EVENT TYPES${NC}
  session.created      Wizard session launched
  session.killed       Wizard session killed
  broadcast.sent       Prompt sent to panes
  capture.completed    Pane output captured
  aggregate.completed  Outputs aggregated
  pane.all_idle        All panes became idle
  dispatch.sent        Per-pane prompts dispatched
  pipeline.started     Pipeline started
  pipeline.completed   Pipeline finished

${BOLD}EXAMPLES${NC}
  wizard events                         # Last 20 events
  wizard events --tail 50               # Last 50 events
  wizard events --type broadcast.sent   # Only broadcast events
  wizard events --json                  # Raw JSONL for piping
  wizard events --clear                 # Clear log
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
        die 2 "Unknown flag: $1. Run 'wizard events --help' for usage."
        ;;
      *)
        shift
        ;;
    esac
  done

  if [[ "$clear" == "true" ]]; then
    if [[ -f "$WIZARD_EVENTS_FILE" ]]; then
      rm -f "$WIZARD_EVENTS_FILE" "${WIZARD_EVENTS_FILE}".{1,2,3}
      log_success "Event log cleared"
    else
      log_info "No event log to clear"
    fi
    return 0
  fi

  if [[ ! -f "$WIZARD_EVENTS_FILE" ]]; then
    log_info "No events recorded yet"
    return 0
  fi

  _filter_since() {
    local since_ts="$1"
    awk -v since="$since_ts" '
      match($0, /"timestamp":"[^"]*"/) {
        ts=substr($0, RSTART+13, RLENGTH-14)
        if (ts >= since) print $0
      }
    '
  }

  local lines
  if command -v jq &>/dev/null; then
    lines=$(jq -c --arg t "$filter_type" --arg s "$since" \
      'select(( $t == "" or .type == $t) and ($s == "" or .timestamp >= $s))' \
      "$WIZARD_EVENTS_FILE" | tail -n "$tail_count")
  else
    if [[ -n "$filter_type" ]]; then
      if [[ -n "$since" ]]; then
        lines=$(grep "\"type\":\"${filter_type}\"" "$WIZARD_EVENTS_FILE" | _filter_since "$since" | tail -n "$tail_count")
      else
        lines=$(grep "\"type\":\"${filter_type}\"" "$WIZARD_EVENTS_FILE" | tail -n "$tail_count")
      fi
    else
      if [[ -n "$since" ]]; then
        lines=$(cat "$WIZARD_EVENTS_FILE" | _filter_since "$since" | tail -n "$tail_count")
      else
        lines=$(tail -n "$tail_count" "$WIZARD_EVENTS_FILE")
      fi
    fi
  fi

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
      if command -v jq &>/dev/null; then
        local ts type session data_str
        ts=$(echo "$line" | jq -r '.timestamp // ""')
        type=$(echo "$line" | jq -r '.type // ""')
        session=$(echo "$line" | jq -r '.session // ""')
        data_str=$(echo "$line" | jq -r '.data // {} | to_entries | map("\(.key)=\(.value)") | join(" ")')
        echo -e "${DIM}${ts}${NC}  ${CYAN}${type}${NC}  ${DIM}${session}${NC}  ${data_str}"
      else
        # Fallback: just print the line with some color
        local ts type
        ts=$(echo "$line" | grep -o '"timestamp":"[^"]*"' | cut -d'"' -f4)
        type=$(echo "$line" | grep -o '"type":"[^"]*"' | cut -d'"' -f4)
        echo -e "${DIM}${ts}${NC}  ${CYAN}${type}${NC}  ${line}"
      fi
    done <<< "$lines"
  fi
}
