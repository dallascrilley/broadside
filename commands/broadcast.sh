#!/bin/bash
# broadside broadcast - Send prompt to all Claude panes

cmd_broadcast_usage() {
  cat <<EOF
${BOLD}broadside broadcast${NC} - Send prompt to all Claude panes

${BOLD}USAGE${NC}
  broadside broadcast <prompt>
  broadside broadcast --file <file>
  echo "prompt" | broadside broadcast

${BOLD}ARGS${NC}
  prompt               The prompt to send to all panes

${BOLD}FLAGS${NC}
  -f, --file <file>    Read prompt from file
  -t, --template       Enable template variable expansion per pane
  --only-idle          Only send to idle panes (skip busy/exited)
  --only-dir <pattern> Only send to panes whose directory matches glob
  --panes <1,3,5>      Only send to specific pane indices (1-based)
  --retries <n>        Retry failed sends up to n times (backoff: 1s, 2s, 4s)
  -y, --yes            Skip confirmation
  -h, --help           Show this help

${BOLD}TEMPLATE VARIABLES${NC}
  {{dir}}              Full path of pane's working directory
  {{basename}}         Directory name only
  {{branch}}           Current git branch in pane directory
  {{index}}            Pane index (0-based)

${BOLD}EXAMPLES${NC}
  broadside broadcast "Create README.md if missing"
  broadside broadcast --file prompts/audit.txt
  broadside broadcast --template "Fix tests in {{basename}}"
  broadside broadcast --only-idle "continue working"
  broadside broadcast --only-dir "api*" "fix the tests"
  broadside broadcast --panes 1,3 "hello"
  echo "Check for security issues" | broadside broadcast -y

${BOLD}NOTES${NC}
  • Sends the prompt followed by Enter to all synchronized panes
  • With --template or any filter flag, sync is temporarily disabled
  • Filters combine with AND logic
  • Use 'broadside status' to monitor progress after broadcasting
EOF
}

# Check if a pane index (1-based) is in a comma-separated list
_pane_in_list() {
  local index=$1
  local csv=$2
  local IFS=','
  for n in $csv; do
    [[ "$n" == "$index" ]] && return 0
  done
  return 1
}

cmd_broadcast() {
  local prompt=""
  local prompt_file=""
  local skip_confirm=false
  local template_mode=false
  local only_idle=false
  local only_dir=""
  local pane_filter=""
  local retries=0

  # Parse flags
  while [[ $# -gt 0 ]]; do
    case $1 in
      -h|--help)
        cmd_broadcast_usage
        exit 0
        ;;
      -f|--file)
        [[ $# -ge 2 ]] || die 2 "Missing value for $1"
        prompt_file="$2"
        shift 2
        ;;
      -t|--template)
        template_mode=true
        shift
        ;;
      --only-idle)
        only_idle=true
        shift
        ;;
      --only-dir)
        [[ $# -ge 2 ]] || die 2 "Missing value for $1"
        only_dir="$2"
        shift 2
        ;;
      --panes)
        [[ $# -ge 2 ]] || die 2 "Missing value for $1"
        pane_filter="$2"
        shift 2
        ;;
      --retries)
        [[ $# -ge 2 ]] || die 2 "Missing value for $1"
        retries="$2"
        shift 2
        ;;
      -y|--yes)
        skip_confirm=true
        shift
        ;;
      -*)
        die 2 "Unknown flag: $1. Run 'broadside broadcast --help' for usage."
        ;;
      *)
        prompt="$1"
        shift
        ;;
    esac
  done

  # Determine if we need per-pane mode
  local per_pane_mode=false
  if [[ "$template_mode" == "true" ]] || [[ "$only_idle" == "true" ]] || \
     [[ -n "$only_dir" ]] || [[ -n "$pane_filter" ]] || [[ "$retries" -gt 0 ]]; then
    per_pane_mode=true
  fi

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
    die 2 "No prompt provided. Run 'broadside broadcast --help' for usage."
  fi

  # Require session
  require_broadside_session
  local session
  session=$(get_broadside_session)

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

  local target_desc="$pane_count panes"
  [[ "$only_idle" == "true" ]] && target_desc="idle panes"
  [[ -n "$only_dir" ]] && target_desc="panes matching '$only_dir'"
  [[ -n "$pane_filter" ]] && target_desc="panes $pane_filter"

  if [[ "$template_mode" == "true" ]]; then
    echo -e "Will expand template and send to ${CYAN}${target_desc}${NC} in session ${CYAN}$session${NC}"
  else
    echo -e "Will send to ${CYAN}${target_desc}${NC} in session ${CYAN}$session${NC}"
  fi
  echo ""

  # Dry-run: show what would be sent and exit
  if is_dry_run; then
    log_dry_run "Would send prompt to $target_desc in session '$session'"
    return 0
  fi

  if [[ "$skip_confirm" != "true" ]] && [[ -t 0 ]]; then
    read -rp "Send prompt? [y/N] " confirm
    if [[ ! "$confirm" =~ ^[Yy]$ ]]; then
      log_info "Cancelled"
      return 0
    fi
  fi

  if [[ "$per_pane_mode" == "true" ]]; then
    # Per-pane mode: disable sync, iterate panes with filters, re-enable sync
    local sync_was_on
    sync_was_on=$(tmux show-window-options -t "$session" -v synchronize-panes 2>/dev/null || echo "off")
    tmux setw -t "$session" synchronize-panes off 2>/dev/null

    local pane_index=0
    local sent_count=0
    local panes
    panes=$(tmux list-panes -t "$session" -F '#{pane_id}|#{pane_current_path}')

    while IFS='|' read -r pane_id pane_path; do
      pane_index=$((pane_index + 1))

      # Filter: --panes (1-based index)
      if [[ -n "$pane_filter" ]]; then
        if ! _pane_in_list "$pane_index" "$pane_filter"; then
          log_verbose "Skipping pane $pane_index (not in filter list)"
          continue
        fi
      fi

      # Filter: --only-idle
      if [[ "$only_idle" == "true" ]]; then
        local status
        status=$(detect_pane_status "$pane_id")
        if [[ "$status" != "idle" ]]; then
          log_verbose "Skipping pane $pane_index ($status)"
          continue
        fi
      fi

      # Filter: --only-dir
      if [[ -n "$only_dir" ]]; then
        local dir_name
        dir_name=$(basename "$pane_path")
        # shellcheck disable=SC2254
        case "$dir_name" in
          $only_dir) ;; # matches glob
          *) log_verbose "Skipping pane $pane_index ($dir_name doesn't match $only_dir)"; continue ;;
        esac
      fi

      # Send (with template expansion if enabled)
      local to_send="$prompt"
      if [[ "$template_mode" == "true" ]]; then
        to_send=$(expand_template "$prompt" "$pane_id" "$((pane_index - 1))")
      fi
      log_verbose "Pane $pane_index ($pane_id): sending"
      if [[ "$retries" -gt 0 ]]; then
        if retry_with_backoff "$retries" 1 2 send_to_pane "$pane_id" "$to_send"; then
          sent_count=$((sent_count + 1))
        else
          log_error "Failed to send to pane $pane_index after $retries retries"
        fi
      else
        send_to_pane "$pane_id" "$to_send"
        sent_count=$((sent_count + 1))
      fi
    done <<< "$panes"

    # Restore sync if it was on
    if [[ "$sync_was_on" == "on" ]]; then
      tmux setw -t "$session" synchronize-panes on 2>/dev/null
    fi

    log_info "Broadcasting to $sent_count of $pane_count panes..."
    emit_event_kv "broadcast.sent" "panes" "$sent_count" "total" "$pane_count" "prompt_length" "${#prompt}" "template" "$template_mode" "filtered" "true" "retries" "$retries"
    log_success "Prompt sent to $sent_count panes"
  else
    # Standard sync broadcast
    log_info "Broadcasting to $pane_count panes..."
    tmux send-keys -t "$session" "$prompt"
    tmux send-keys -t "$session" Enter

    emit_event_kv "broadcast.sent" "panes" "$pane_count" "prompt_length" "${#prompt}" "template" "false"
    log_success "Prompt sent to $pane_count panes"
  fi

  echo ""
  echo -e "  ${DIM}Monitor progress:${NC} broadside status --watch"
  echo -e "  ${DIM}Wait for completion:${NC} broadside wait"
}
