#!/bin/bash
# wizard broadcast - Send prompt to all Claude panes

cmd_broadcast_usage() {
  cat <<EOF
${BOLD}wizard broadcast${NC} - Send prompt to all Claude panes

${BOLD}USAGE${NC}
  wizard broadcast <prompt>
  wizard broadcast --file <file>
  echo "prompt" | wizard broadcast

${BOLD}ARGS${NC}
  prompt               The prompt to send to all panes

${BOLD}FLAGS${NC}
  -f, --file <file>    Read prompt from file
  -y, --yes            Skip confirmation
  -h, --help           Show this help

${BOLD}EXAMPLES${NC}
  wizard broadcast "Create README.md if missing"
  wizard broadcast --file prompts/audit.txt
  echo "Check for security issues" | wizard broadcast -y

${BOLD}NOTES${NC}
  • Sends the prompt followed by Enter to all synchronized panes
  • Panes must have sync enabled (default with wizard launch)
  • Use 'wizard status' to monitor progress after broadcasting
EOF
}

cmd_broadcast() {
  local prompt=""
  local prompt_file=""
  local skip_confirm=false

  # Parse flags
  while [[ $# -gt 0 ]]; do
    case $1 in
      -h|--help)
        cmd_broadcast_usage
        exit 0
        ;;
      -f|--file)
        prompt_file="$2"
        shift 2
        ;;
      -y|--yes)
        skip_confirm=true
        shift
        ;;
      -*)
        die 2 "Unknown flag: $1. Run 'wizard broadcast --help' for usage."
        ;;
      *)
        prompt="$1"
        shift
        ;;
    esac
  done

  # Get prompt from file if specified
  if [[ -n "$prompt_file" ]]; then
    [[ -f "$prompt_file" ]] || die 1 "File not found: $prompt_file"
    prompt="$(cat "$prompt_file")"
  fi

  # Get prompt from stdin if not provided
  if [[ -z "$prompt" ]] && [[ ! -t 0 ]]; then
    prompt="$(cat)"
  fi

  # Require prompt
  if [[ -z "$prompt" ]]; then
    die 2 "No prompt provided. Run 'wizard broadcast --help' for usage."
  fi

  # Require session
  require_wizard_session
  local session
  session=$(get_wizard_session)

  # Get pane count
  local pane_count
  pane_count=$(tmux list-panes -t "$session" 2>/dev/null | wc -l | tr -d ' ')

  # Show preview
  echo -e "${BOLD}Prompt:${NC}"
  echo -e "${DIM}────────────────────────────────────────${NC}"
  echo "$prompt" | head -10
  if [[ $(echo "$prompt" | wc -l) -gt 10 ]]; then
    echo -e "${DIM}... ($(echo "$prompt" | wc -l) lines total)${NC}"
  fi
  echo -e "${DIM}────────────────────────────────────────${NC}"
  echo ""
  echo -e "Will send to ${CYAN}$pane_count${NC} panes in session ${CYAN}$session${NC}"
  echo ""

  # Dry-run: show what would be sent and exit
  if is_dry_run; then
    log_dry_run "Would send prompt to $pane_count panes in session '$session'"
    return 0
  fi

  if [[ "$skip_confirm" != "true" ]] && [[ -t 0 ]]; then
    read -rp "Send prompt? [y/N] " confirm
    if [[ ! "$confirm" =~ ^[Yy]$ ]]; then
      log_info "Cancelled"
      exit 0
    fi
  fi

  # Send to all panes (sync should be on, but we'll send to first pane)
  # The synchronized-panes setting will broadcast to all
  log_info "Broadcasting to $pane_count panes..."

  # Send the prompt text
  tmux send-keys -t "$session" "$prompt"
  # Send Enter to submit
  tmux send-keys -t "$session" Enter

  emit_event "broadcast.sent" "panes=$pane_count" "prompt_length=${#prompt}"
  log_success "Prompt sent to $pane_count panes"
  echo ""
  echo -e "  ${DIM}Monitor progress:${NC} wizard status --watch"
  echo -e "  ${DIM}Wait for completion:${NC} wizard wait"
}
