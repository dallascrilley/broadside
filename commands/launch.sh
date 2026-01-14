#!/bin/bash
# wizard launch - Spawn Claude in directories

cmd_launch_usage() {
  cat <<EOF
${BOLD}wizard launch${NC} - Spawn Claude in multiple directories

${BOLD}USAGE${NC}
  wizard launch [directory] [flags]

${BOLD}ARGS${NC}
  directory             Base directory (default: current directory)

${BOLD}FLAGS${NC}
  -p, --pattern <glob>  Directory pattern (e.g., 'packages/*')
  -m, --model <model>   Claude model: haiku, sonnet, opus (default: haiku)
  --max <n>             Maximum panes (default: 8, or WIZARD_MAX_PANES)
  --no-sync             Don't enable synchronized panes
  --no-attach           Don't attach to session after creating
  -h, --help            Show this help

${BOLD}EXAMPLES${NC}
  wizard launch                              # Subdirs of cwd
  wizard launch ~/projects                   # Subdirs of ~/projects
  wizard launch --pattern 'apps/*'           # Only apps/*
  wizard launch --model opus --max 4         # 4 panes with Opus

${BOLD}MODELS${NC}
  haiku   Fast, cheap - good for bulk operations (default)
  sonnet  Balanced - general purpose
  opus    Most capable - complex tasks
EOF
}

cmd_launch() {
  local target_dir="."
  local pattern=""
  local model="$DEFAULT_MODEL"
  local provider_override=""
  local provider="$DEFAULT_PROVIDER"
  local max_panes="$DEFAULT_MAX_PANES"
  local sync=true
  local attach=true

  # Parse flags
  while [[ $# -gt 0 ]]; do
    case $1 in
      -h|--help)
        cmd_launch_usage
        exit 0
        ;;
      -p|--pattern)
        pattern="$2"
        shift 2
        ;;
      -m|--model)
        model="$2"
        shift 2
        ;;
      --codex)
        if [[ -n "$provider_override" && "$provider_override" != "codex" ]]; then
          die 2 "Only one provider flag may be set."
        fi
        provider_override="codex"
        shift
        ;;
      --gemini)
        if [[ -n "$provider_override" && "$provider_override" != "gemini" ]]; then
          die 2 "Only one provider flag may be set."
        fi
        provider_override="gemini"
        shift
        ;;
      --opencode)
        if [[ -n "$provider_override" && "$provider_override" != "opencode" ]]; then
          die 2 "Only one provider flag may be set."
        fi
        provider_override="opencode"
        shift
        ;;
      --max)
        max_panes="$2"
        shift 2
        ;;
      --no-sync)
        sync=false
        shift
        ;;
      --no-attach)
        attach=false
        shift
        ;;
      -*)
        die 2 "Unknown flag: $1. Run 'wizard launch --help' for usage."
        ;;
      *)
        target_dir="$1"
        shift
        ;;
    esac
  done

  if [[ -n "$provider_override" ]]; then
    provider="$provider_override"
  fi

  check_provider "$provider"

  if ! validate_model_for_provider "$provider" "$model"; then
    if [[ "$provider" == "claude" ]]; then
      die 2 "Invalid model: $model. Must be haiku, sonnet, or opus."
    fi
    die 2 "Invalid model: $model."
  fi

  # Resolve target directory
  target_dir="$(cd "$target_dir" 2>/dev/null && pwd)" || die 1 "Directory not found: $target_dir"

  # Get directories (bash 3.x compatible - no mapfile)
  local dirs=()
  while IFS= read -r dir; do
    [[ -n "$dir" ]] && dirs+=("$dir")
  done < <(expand_pattern "$target_dir" "$pattern")

  if [[ ${#dirs[@]} -eq 0 ]]; then
    die 1 "No directories found matching pattern in $target_dir"
  fi

  log_info "Found ${#dirs[@]} directories"

  # Limit panes
  if [[ ${#dirs[@]} -gt $max_panes ]]; then
    log_warn "Limiting to $max_panes panes (found ${#dirs[@]})"
    dirs=("${dirs[@]:0:$max_panes}")
  fi

  # Session name
  local base_name
  base_name=$(basename "$target_dir")
  local session_name="${SESSION_PREFIX}-${base_name}"

  # Kill existing session if present
  tmux kill-session -t "$session_name" 2>/dev/null || true

  # Build provider command with model
  local provider_cmd
  provider_cmd="$(build_provider_command "$provider" "$model")" || die 1 "Failed to build provider command."

  # Create session with first directory
  local first_dir="${dirs[0]}"
  log_verbose "Creating session in: $first_dir"
  tmux new-session -d -s "$session_name" -c "$first_dir" "$provider_cmd"

  # Add panes for remaining directories
  for ((i = 1; i < ${#dirs[@]}; i++)); do
    local dir="${dirs[$i]}"
    log_verbose "Adding pane: $dir"
    tmux split-window -t "$session_name" -c "$dir" "$provider_cmd"
    tmux select-layout -t "$session_name" tiled
  done

  # Final layout
  tmux select-layout -t "$session_name" tiled

  # Enable sync
  if $sync; then
    tmux setw -t "$session_name" synchronize-panes on
  fi

  # Store session metadata for later commands
  ensure_config_dir
  cat > "$CONFIG_DIR/current-session.json" <<EOF
{
  "session": "$session_name",
  "provider": "$provider",
  "model": "$model",
  "directories": $(printf '%s\n' "${dirs[@]}" | jq -R . | jq -s .),
  "sync": $sync,
  "created": "$(date -Iseconds)"
}
EOF

  # Output
  log_success "Created session '${CYAN}$session_name${NC}' with ${#dirs[@]} panes"
  echo ""
  echo -e "  ${DIM}Provider:${NC} $provider"
  echo -e "  ${DIM}Model:${NC}    $model"
  echo -e "  ${DIM}Sync:${NC}     $( $sync && echo 'ON (commands go to all panes)' || echo 'OFF' )"
  echo ""
  echo -e "  ${DIM}Directories:${NC}"
  for dir in "${dirs[@]}"; do
    echo -e "    ${DIM}•${NC} $(basename "$dir")"
  done
  echo ""

  if $attach; then
    log_info "Attaching to session..."
    echo -e "  ${DIM}Tip: Use 'wizard broadcast \"your prompt\"' to send to all panes${NC}"
    echo ""
    sleep 1
    tmux attach -t "$session_name"
  else
    echo -e "Attach with: ${BOLD}tmux attach -t $session_name${NC}"
  fi
}
