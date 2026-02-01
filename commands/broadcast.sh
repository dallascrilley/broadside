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
  -t, --template       Enable template variable expansion per pane
  -y, --yes            Skip confirmation
  -h, --help           Show this help

${BOLD}TEMPLATE VARIABLES${NC}
  {{dir}}              Full path of pane's working directory
  {{basename}}         Directory name only
  {{branch}}           Current git branch in pane directory
  {{index}}            Pane index (0-based)

${BOLD}EXAMPLES${NC}
  wizard broadcast "Create README.md if missing"
  wizard broadcast --file prompts/audit.txt
  wizard broadcast --template "Fix tests in {{basename}}"
  echo "Check for security issues" | wizard broadcast -y

${BOLD}NOTES${NC}
  • Sends the prompt followed by Enter to all synchronized panes
  • With --template, sync is temporarily disabled for per-pane delivery
  • Use 'wizard status' to monitor progress after broadcasting
EOF
}

cmd_broadcast() {
  local prompt=""
  local prompt_file=""
  local skip_confirm=false
  local template_mode=false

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
      -t|--template)
        template_mode=true
        shift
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
  if [[ "$template_mode" == "true" ]]; then
    echo -e "Will expand template and send to ${CYAN}$pane_count${NC} panes in session ${CYAN}$session${NC}"
  else
    echo -e "Will send to ${CYAN}$pane_count${NC} panes in session ${CYAN}$session${NC}"
  fi
  echo ""

  # Dry-run: show what would be sent and exit
  if is_dry_run; then
    if [[ "$template_mode" == "true" ]]; then
      log_dry_run "Would expand template and send to $pane_count panes in session '$session'"
    else
      log_dry_run "Would send prompt to $pane_count panes in session '$session'"
    fi
    return 0
  fi

  if [[ "$skip_confirm" != "true" ]] && [[ -t 0 ]]; then
    read -rp "Send prompt? [y/N] " confirm
    if [[ ! "$confirm" =~ ^[Yy]$ ]]; then
      log_info "Cancelled"
      exit 0
    fi
  fi

  log_info "Broadcasting to $pane_count panes..."

  if [[ "$template_mode" == "true" ]]; then
    # Template mode: disable sync, send per-pane expanded prompt, re-enable sync
    local sync_was_on
    sync_was_on=$(tmux show-window-options -t "$session" -v synchronize-panes 2>/dev/null || echo "off")
    tmux setw -t "$session" synchronize-panes off 2>/dev/null

    local pane_index=0
    local panes
    panes=$(tmux list-panes -t "$session" -F '#{pane_id}')

    while read -r pane_id; do
      local expanded
      expanded=$(expand_template "$prompt" "$pane_id" "$pane_index")
      log_verbose "Pane $pane_index ($pane_id): $expanded"
      send_to_pane "$pane_id" "$expanded"
      ((pane_index++))
    done <<< "$panes"

    # Restore sync if it was on
    if [[ "$sync_was_on" == "on" ]]; then
      tmux setw -t "$session" synchronize-panes on 2>/dev/null
    fi
  else
    # Standard sync broadcast
    tmux send-keys -t "$session" "$prompt"
    tmux send-keys -t "$session" Enter
  fi

  emit_event "broadcast.sent" "panes=$pane_count" "prompt_length=${#prompt}" "template=$template_mode"
  log_success "Prompt sent to $pane_count panes"
  echo ""
  echo -e "  ${DIM}Monitor progress:${NC} wizard status --watch"
  echo -e "  ${DIM}Wait for completion:${NC} wizard wait"
}
