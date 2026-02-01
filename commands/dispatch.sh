#!/bin/bash
# wizard dispatch - Send unique prompts to each pane

cmd_dispatch_usage() {
  cat <<EOF
${BOLD}wizard dispatch${NC} - Send unique prompts to each pane

${BOLD}USAGE${NC}
  wizard dispatch --file <prompts.txt>
  wizard dispatch --json <map.json>

${BOLD}FLAGS${NC}
  --file <file>        Prompts file (line N = pane N)
  --json <file>        JSON map file (directory path -> prompt)
  --template           Expand template variables in each prompt
  --skip-unmatched     Skip panes without a matching prompt (default: error)
  -y, --yes            Skip confirmation
  -h, --help           Show this help

${BOLD}FILE FORMAT${NC}
  One prompt per line. Line 1 goes to pane 1, line 2 to pane 2, etc.
  Empty lines are skipped (pane gets no prompt).

${BOLD}JSON FORMAT${NC}
  {
    "/path/to/dir": "prompt for this dir",
    "/path/to/other": "prompt for other dir"
  }

  Keys can be full paths or directory basenames.

${BOLD}TEMPLATE VARIABLES${NC}
  {{dir}}              Full path of pane's working directory
  {{basename}}         Directory name only
  {{branch}}           Current git branch in pane directory
  {{index}}            Pane index (0-based)

${BOLD}EXAMPLES${NC}
  wizard dispatch --file prompts.txt
  wizard dispatch --json tasks.json
  wizard dispatch --file prompts.txt --template
  wizard dispatch --json tasks.json --skip-unmatched

${BOLD}NOTES${NC}
  • Temporarily disables pane sync for individual delivery
  • Logs which pane received which prompt (use -v for details)
  • Use 'wizard status' to monitor progress after dispatching
EOF
}

cmd_dispatch() {
  local prompt_file=""
  local json_file=""
  local template_mode=false
  local skip_unmatched=false
  local skip_confirm=false

  while [[ $# -gt 0 ]]; do
    case $1 in
      -h|--help)
        cmd_dispatch_usage
        exit 0
        ;;
      --file)
        [[ $# -ge 2 ]] || die 2 "Missing value for $1"
        prompt_file="$2"
        shift 2
        ;;
      --json)
        [[ $# -ge 2 ]] || die 2 "Missing value for $1"
        json_file="$2"
        shift 2
        ;;
      --template)
        template_mode=true
        shift
        ;;
      --skip-unmatched)
        skip_unmatched=true
        shift
        ;;
      -y|--yes)
        skip_confirm=true
        shift
        ;;
      -*)
        die 2 "Unknown flag: $1. Run 'wizard dispatch --help' for usage."
        ;;
      *)
        shift
        ;;
    esac
  done

  # Require exactly one input mode
  if [[ -z "$prompt_file" ]] && [[ -z "$json_file" ]]; then
    die 2 "Must specify --file or --json. Run 'wizard dispatch --help' for usage."
  fi
  if [[ -n "$prompt_file" ]] && [[ -n "$json_file" ]]; then
    die 2 "Cannot use both --file and --json."
  fi

  # Validate input file exists
  if [[ -n "$prompt_file" ]]; then
    [[ -f "$prompt_file" ]] || die 1 "File not found: $prompt_file"
  fi
  if [[ -n "$json_file" ]]; then
    [[ -f "$json_file" ]] || die 1 "File not found: $json_file"
    command -v jq &>/dev/null || die 1 "jq required for --json mode"
  fi

  # Require session
  require_wizard_session
  local session
  session=$(get_wizard_session)

  # Get panes
  local panes
  panes=$(tmux list-panes -t "$session" -F '#{pane_id}|#{pane_current_path}')
  local pane_count
  pane_count=$(echo "$panes" | wc -l | tr -d ' ')

  if [[ -n "$prompt_file" ]]; then
    _dispatch_from_file "$session" "$prompt_file" "$panes" "$pane_count" \
      "$template_mode" "$skip_unmatched" "$skip_confirm"
  else
    _dispatch_from_json "$session" "$json_file" "$panes" "$pane_count" \
      "$template_mode" "$skip_unmatched" "$skip_confirm"
  fi
}

_dispatch_from_file() {
  local session="$1"
  local prompt_file="$2"
  local panes="$3"
  local pane_count="$4"
  local template_mode="$5"
  local skip_unmatched="$6"
  local skip_confirm="$7"

  # Read prompts into array
  local prompts=()
  while IFS= read -r line; do
    prompts+=("$line")
  done < "$prompt_file"

  local prompt_count=${#prompts[@]}

  if [[ "$skip_unmatched" != "true" ]] && [[ "$prompt_count" -ne "$pane_count" ]]; then
    die 2 "Prompt count ($prompt_count) doesn't match pane count ($pane_count). Use --skip-unmatched to allow."
  fi

  echo -e "Dispatching ${CYAN}$prompt_count${NC} prompts to ${CYAN}$pane_count${NC} panes in session ${CYAN}$session${NC}"
  echo ""

  if is_dry_run; then
    local i=0
    while IFS='|' read -r pane_id pane_path; do
      local dir_name
      dir_name=$(basename "$pane_path")
      if [[ $i -lt $prompt_count ]] && [[ -n "${prompts[$i]}" ]]; then
        log_dry_run "Pane $((i+1)) ($dir_name): ${prompts[$i]:0:60}..."
      else
        log_dry_run "Pane $((i+1)) ($dir_name): (no prompt)"
      fi
      i=$((i + 1))
    done <<< "$panes"
    return 0
  fi

  if [[ "$skip_confirm" != "true" ]] && [[ -t 0 ]]; then
    read -rp "Dispatch prompts? [y/N] " confirm
    if [[ ! "$confirm" =~ ^[Yy]$ ]]; then
      log_info "Cancelled"
      return 0
    fi
  fi

  # Disable sync
  local sync_was_on
  sync_was_on=$(tmux show-window-options -t "$session" -v synchronize-panes 2>/dev/null || echo "off")
  tmux setw -t "$session" synchronize-panes off 2>/dev/null

  local sent_count=0
  local pane_index=0

  while IFS='|' read -r pane_id pane_path; do
    if [[ $pane_index -lt $prompt_count ]] && [[ -n "${prompts[$pane_index]}" ]]; then
      local to_send="${prompts[$pane_index]}"
      if [[ "$template_mode" == "true" ]]; then
        to_send=$(expand_template "$to_send" "$pane_id" "$pane_index")
      fi
      local dir_name
      dir_name=$(basename "$pane_path")
      log_verbose "Pane $((pane_index+1)) ($dir_name): $to_send"
      send_to_pane "$pane_id" "$to_send"
      sent_count=$((sent_count + 1))
    fi
    pane_index=$((pane_index + 1))
  done <<< "$panes"

  # Restore sync
  if [[ "$sync_was_on" == "on" ]]; then
    tmux setw -t "$session" synchronize-panes on 2>/dev/null
  fi

  emit_event_kv "dispatch.sent" "panes" "$sent_count" "total" "$pane_count" "mode" "file"
  log_success "Dispatched prompts to $sent_count panes"
  echo ""
  echo -e "  ${DIM}Monitor progress:${NC} wizard status --watch"
}

_dispatch_from_json() {
  local session="$1"
  local json_file="$2"
  local panes="$3"
  local pane_count="$4"
  local template_mode="$5"
  local skip_unmatched="$6"
  local skip_confirm="$7"

  echo -e "Dispatching from JSON to ${CYAN}$pane_count${NC} panes in session ${CYAN}$session${NC}"
  echo ""

  if is_dry_run; then
    while IFS='|' read -r pane_id pane_path; do
      local dir_name
      dir_name=$(basename "$pane_path")
      local prompt_for_pane
      prompt_for_pane=$(jq -r --arg p "$pane_path" --arg b "$dir_name" \
        '.[$p] // .[$b] // empty' "$json_file" 2>/dev/null)
      if [[ -n "$prompt_for_pane" ]]; then
        log_dry_run "($dir_name): ${prompt_for_pane:0:60}..."
      else
        log_dry_run "($dir_name): (no matching prompt)"
      fi
    done <<< "$panes"
    return 0
  fi

  if [[ "$skip_confirm" != "true" ]] && [[ -t 0 ]]; then
    read -rp "Dispatch prompts? [y/N] " confirm
    if [[ ! "$confirm" =~ ^[Yy]$ ]]; then
      log_info "Cancelled"
      return 0
    fi
  fi

  # Disable sync
  local sync_was_on
  sync_was_on=$(tmux show-window-options -t "$session" -v synchronize-panes 2>/dev/null || echo "off")
  tmux setw -t "$session" synchronize-panes off 2>/dev/null

  local sent_count=0
  local unmatched_count=0
  local pane_index=0

  while IFS='|' read -r pane_id pane_path; do
    local dir_name
    dir_name=$(basename "$pane_path")

    # Look up by full path first, then by basename
    local prompt_for_pane
    prompt_for_pane=$(jq -r --arg p "$pane_path" --arg b "$dir_name" \
      '.[$p] // .[$b] // empty' "$json_file" 2>/dev/null)

    if [[ -n "$prompt_for_pane" ]]; then
      local to_send="$prompt_for_pane"
      if [[ "$template_mode" == "true" ]]; then
        to_send=$(expand_template "$to_send" "$pane_id" "$pane_index")
      fi
      log_verbose "Pane $((pane_index+1)) ($dir_name): $to_send"
      send_to_pane "$pane_id" "$to_send"
      sent_count=$((sent_count + 1))
    else
      unmatched_count=$((unmatched_count + 1))
      if [[ "$skip_unmatched" != "true" ]]; then
        # Restore sync before dying
        if [[ "$sync_was_on" == "on" ]]; then
          tmux setw -t "$session" synchronize-panes on 2>/dev/null
        fi
        die 2 "No prompt for pane $((pane_index+1)) ($dir_name). Use --skip-unmatched to allow."
      fi
      log_verbose "Pane $((pane_index+1)) ($dir_name): no matching prompt, skipping"
    fi
    pane_index=$((pane_index + 1))
  done <<< "$panes"

  # Restore sync
  if [[ "$sync_was_on" == "on" ]]; then
    tmux setw -t "$session" synchronize-panes on 2>/dev/null
  fi

  emit_event_kv "dispatch.sent" "panes" "$sent_count" "total" "$pane_count" "unmatched" "$unmatched_count" "mode" "json"
  log_success "Dispatched prompts to $sent_count panes ($unmatched_count unmatched)"
  echo ""
  echo -e "  ${DIM}Monitor progress:${NC} wizard status --watch"
}
