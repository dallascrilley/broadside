#!/bin/bash
# broadside kill - Kill the broadside session

cmd_kill_usage() {
  cat <<EOF
${BOLD}broadside kill${NC} - Kill the broadside session

${BOLD}USAGE${NC}
  broadside kill [flags]

${BOLD}FLAGS${NC}
  -y, --yes            Skip confirmation
  -h, --help           Show this help

${BOLD}EXAMPLES${NC}
  broadside kill          # Kill with confirmation
  broadside kill -y       # Kill without confirmation
EOF
}

cmd_kill() {
  local skip_confirm=false

  # Parse flags
  while [[ $# -gt 0 ]]; do
    case $1 in
      -h|--help)
        cmd_kill_usage
        exit 0
        ;;
      -y|--yes)
        skip_confirm=true
        shift
        ;;
      -*)
        die 2 "Unknown flag: $1. Run 'broadside kill --help' for usage."
        ;;
      *)
        shift
        ;;
    esac
  done

  if ! has_broadside_session; then
    log_info "No broadside session active"
    exit 0
  fi

  local session
  session=$(get_broadside_session)

  # Get pane count
  local pane_count
  pane_count=$(tmux list-panes -t "$session" 2>/dev/null | wc -l | tr -d ' ')

  echo -e "Session: ${CYAN}$session${NC} ($pane_count panes)"
  echo ""

  if [[ "$skip_confirm" != "true" ]] && [[ -t 0 ]]; then
    read -rp "Kill this session? [y/N] " confirm
    if [[ ! "$confirm" =~ ^[Yy]$ ]]; then
      log_info "Cancelled"
      exit 0
    fi
  fi

  if is_dry_run; then
    log_dry_run "Would kill session '$session' ($pane_count panes)"
    return 0
  fi

  tmux kill-session -t "$session"
  emit_event_kv "session.killed" "panes" "$pane_count" "session" "$session"
  log_success "Killed session: $session"

  # Clean up config
  rm -f "$CONFIG_DIR/current-session.json"
}
