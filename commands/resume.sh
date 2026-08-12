#!/bin/bash
# broadside resume - Re-attach to an existing broadside session

cmd_resume_usage() {
  cat <<EOF
${BOLD}broadside resume${NC} - Re-attach to an existing broadside session

${BOLD}USAGE${NC}
  broadside resume [flags]

${BOLD}FLAGS${NC}
  --cleanup             Clean up stale session file and exit
  -h, --help            Show this help

${BOLD}DESCRIPTION${NC}
  Re-attaches to a broadside session that was previously detached. If the tmux
  session still exists, broadside updates the session metadata timestamp and
  attaches. If the session was killed externally, broadside detects the stale
  state and offers to clean up.

${BOLD}EXAMPLES${NC}
  broadside resume                   # Re-attach to last broadside session
  broadside resume --cleanup         # Remove stale session metadata
  broadside --session my-sess resume # Resume a specific session
EOF
}

cmd_resume() {
  local cleanup_only=false

  while [[ $# -gt 0 ]]; do
    case $1 in
      -h|--help)
        cmd_resume_usage
        exit 0
        ;;
      --cleanup)
        cleanup_only=true
        shift
        ;;
      -*)
        die 2 "Unknown flag: $1. Run 'broadside resume --help' for usage."
        ;;
      *)
        die 2 "Unexpected argument: $1. Run 'broadside resume --help' for usage."
        ;;
    esac
  done

  local config_file="$CONFIG_DIR/current-session.json"

  # If --cleanup, just remove stale metadata
  if $cleanup_only; then
    cleanup_stale_session
    return 0
  fi

  # Check for session metadata
  if [[ ! -f "$config_file" ]]; then
    die 4 "No broadside session metadata found. Run 'broadside launch' first."
  fi

  local session_name
  session_name=$(jq -r '.session // empty' "$config_file" 2>/dev/null)

  # Allow --session override
  if [[ -n "${BROADSIDE_SESSION:-}" ]]; then
    session_name="$BROADSIDE_SESSION"
  fi

  if [[ -z "$session_name" ]]; then
    die 4 "Invalid session metadata. Run 'broadside launch' to start a new session."
  fi

  # Check if tmux session still exists
  if tmux has-session -t "$session_name" 2>/dev/null; then
    # Session is alive — update metadata timestamp and attach
    update_session_timestamp "$config_file"
    emit_event_kv "session.resumed" "session" "$session_name"

    log_success "Resuming session '${CYAN}$session_name${NC}'"
    echo ""

    # Show current pane count
    local pane_count
    pane_count=$(tmux list-panes -t "$session_name" 2>/dev/null | wc -l | tr -d ' ')
    echo -e "  ${DIM}Panes:${NC}  $pane_count"

    # Show provider/model from metadata
    local provider model
    provider=$(jq -r '.provider // "unknown"' "$config_file" 2>/dev/null)
    model=$(jq -r '.model // "unknown"' "$config_file" 2>/dev/null)
    echo -e "  ${DIM}Provider:${NC} $provider"
    [[ -n "$model" && "$model" != "null" ]] && echo -e "  ${DIM}Model:${NC}    $model"
    echo ""

    tmux_attach_or_switch "$session_name"
  else
    # Session is stale
    log_warn "Session '${CYAN}$session_name${NC}' no longer exists in tmux."
    echo ""
    echo -e "  The tmux session was likely killed externally."
    echo -e "  Run ${BOLD}broadside resume --cleanup${NC} to remove stale metadata,"
    echo -e "  or ${BOLD}broadside launch${NC} to start a new session."
    emit_event_kv "session.stale_detected" "session" "$session_name"
    exit 4
  fi
}
