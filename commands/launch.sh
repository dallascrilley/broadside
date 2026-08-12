#!/bin/bash
# broadside launch - Spawn a model provider in directories

cmd_launch_usage() {
  cat <<EOF
${BOLD}broadside launch${NC} - Spawn a model provider in multiple directories

${BOLD}USAGE${NC}
  broadside launch [directory] [flags]

${BOLD}ARGS${NC}
  directory             Base directory (default: current directory)

${BOLD}FLAGS${NC}
  -p, --pattern <glob>  Directory pattern (e.g., 'packages/*')
  -m, --model <model>   Model name (provider-specific) (default: haiku for claude)
  --codex               Use Codex provider
  --gemini              Use Gemini provider
  --opencode            Use OpenCode provider
  --panes-only          Create panes only (no agents started)
  --no-agents           Alias for --panes-only
  --max <n>             Maximum panes (default: 8, or BROADSIDE_MAX_PANES)
  --no-sync             Don't enable synchronized panes
  --no-attach           Don't attach to session after creating
  --filter-has-file <f> Only include dirs with this file (repeatable, AND logic)
  --filter-branch <b>   Only include git repos on this branch (repeatable, OR logic)
  --resume              Resume existing session instead of re-launching
  --changed[=base]      Only dirs with changes vs base branch (default: main)
  --changed-uncommitted Only dirs with uncommitted changes
  --depth <n>           Directory depth for --changed mapping (default: 1)
  -i, --interactive     Select directories via TUI checklist (requires gum or fzf)
  -h, --help            Show this help

${BOLD}EXAMPLES${NC}
  broadside launch                              # Subdirs of cwd
  broadside launch ~/projects                   # Subdirs of ~/projects
  broadside launch --pattern 'apps/*'           # Only apps/*
  broadside launch --codex --model gpt-4.1       # Use Codex provider
  broadside launch --gemini --model gemini-1.5-pro
  broadside launch --opencode --model opencode-1
  broadside launch --model opus --max 4         # 4 panes with Opus
  broadside launch --filter-has-file package.json  # Only JS/TS projects
  broadside launch --filter-branch main         # Only repos on main branch
  broadside launch --filter-has-file Cargo.toml --filter-branch dev  # Rust on dev
  broadside launch --changed                    # Only dirs with changes vs main
  broadside launch --changed=develop            # Only dirs with changes vs develop
  broadside launch --changed-uncommitted        # Only dirs with uncommitted changes
  broadside launch -i                           # Interactive directory selection
  broadside launch -i --filter-has-file .git    # Interactive, pre-filtered to git repos

${BOLD}MODELS${NC}
  For provider=claude: haiku, sonnet, opus
  For other providers: pass that provider's model name (e.g., gpt-4.1, gemini-1.5-pro)

${BOLD}NOTES${NC}
  Dot-directories and broadside's own output directory (./broadside-output,
  written by 'broadside capture') are never treated as projects.
  Override the exclusion list with BROADSIDE_EXCLUDE_DIRS="a b c".
EOF
}

cmd_launch() {
  local target_dir="."
  local pattern=""
  local model="$DEFAULT_MODEL"
  local model_override=false
  local provider_override=""
  local provider="$DEFAULT_PROVIDER"
  local max_panes="$DEFAULT_MAX_PANES"
  local sync=true
  local attach=true
  local panes_only=false
  local filter_files=()
  local filter_branches=()
  local resume=false
  local changed_base=""
  local changed_uncommitted=false
  local changed_depth=1
  local interactive=false

  # Parse flags
  while [[ $# -gt 0 ]]; do
    case $1 in
      -h|--help)
        cmd_launch_usage
        exit 0
        ;;
      -p|--pattern)
        [[ $# -ge 2 ]] || die 2 "Missing value for $1"
        pattern="$2"
        shift 2
        ;;
      -m|--model)
        [[ $# -ge 2 ]] || die 2 "Missing value for $1"
        model="$2"
        model_override=true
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
      --panes-only|--no-agents)
        panes_only=true
        shift
        ;;
      --max)
        [[ $# -ge 2 ]] || die 2 "Missing value for $1"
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
      --filter-has-file)
        [[ $# -ge 2 ]] || die 2 "Missing value for $1"
        filter_files+=("$2")
        shift 2
        ;;
      --filter-branch)
        [[ $# -ge 2 ]] || die 2 "Missing value for $1"
        filter_branches+=("$2")
        shift 2
        ;;
      --resume)
        resume=true
        shift
        ;;
      --changed=*)
        changed_base="${1#*=}"
        shift
        ;;
      --changed)
        changed_base="main"
        shift
        ;;
      --changed-uncommitted)
        changed_uncommitted=true
        shift
        ;;
      --depth)
        [[ $# -ge 2 ]] || die 2 "Missing value for $1"
        changed_depth="$2"
        shift 2
        ;;
      -i|--interactive)
        interactive=true
        shift
        ;;
      -*)
        die 2 "Unknown flag: $1. Run 'broadside launch --help' for usage."
        ;;
      *)
        target_dir="$1"
        shift
        ;;
    esac
  done

  # --resume: delegate to resume command
  # --resume: delegate to resume command
  # shellcheck disable=SC2119
  if $resume; then
    source "$SCRIPT_DIR/commands/resume.sh"
    cmd_resume
    return $?
  fi

  if [[ -n "$provider_override" ]]; then
    provider="$provider_override"
  fi

  if $panes_only; then
    provider="shell"
    model=""
  else
    if [[ "$provider" != "claude" ]] && [[ "$model_override" != "true" ]] && [[ -z "${BROADSIDE_MODEL:-}" ]]; then
      die 2 "Model required for provider '$provider'. Provide --model <name>."
    fi

    # --dry-run previews and executes nothing, so a missing provider CLI is
    # not a blocker there - it is exactly what the preview should tell you.
    if is_dry_run; then
      # check_provider dies (exit 3) rather than returning, so run it in a
      # subshell to turn the missing CLI into a warning instead of a stop.
      if ! ( check_provider "$provider" ) >/dev/null 2>&1; then
        log_warn "Provider CLI '$provider' not found; this is a preview only. Install it before a real run."
      fi
    else
      check_provider "$provider"
    fi

    if ! validate_model_for_provider "$provider" "$model"; then
      if [[ "$provider" == "claude" ]]; then
        die 2 "Invalid model: $model. Must be haiku, sonnet, or opus."
      fi
      die 2 "Invalid model: $model."
    fi
  fi

  # Resolve target directory
  target_dir="$(cd "$target_dir" >/dev/null 2>&1 && pwd)" || die 1 "Directory not found: $target_dir"

  # Get directories (bash 3.x compatible - no mapfile)
  local dirs=()
  while IFS= read -r dir; do
    [[ -n "$dir" ]] && dirs+=("$dir")
  done < <(expand_pattern "$target_dir" "$pattern")

  if [[ ${#dirs[@]} -eq 0 ]]; then
    die 1 "No directories found matching pattern in $target_dir"
  fi

  local total_found=${#dirs[@]}

  # Apply git-aware change filters
  if [[ -n "$changed_base" ]] || [[ "$changed_uncommitted" == "true" ]]; then
    local changed_dirs=()
    if [[ "$changed_uncommitted" == "true" ]]; then
      while IFS= read -r d; do
        [[ -n "$d" ]] && changed_dirs+=("$d")
      done < <(get_changed_dirs_uncommitted "$target_dir" "$changed_depth")
    else
      while IFS= read -r d; do
        [[ -n "$d" ]] && changed_dirs+=("$d")
      done < <(get_changed_dirs_branch "$target_dir" "$changed_base" "$changed_depth")
    fi

    # Intersect with expanded dirs
    local intersected=()
    for dir in "${dirs[@]+"${dirs[@]}"}"; do
      for cd in "${changed_dirs[@]+"${changed_dirs[@]}"}"; do
        if [[ "$dir" == "$cd" ]]; then
          intersected+=("$dir")
          break
        fi
      done
    done

    local skipped_changed=$((total_found - ${#intersected[@]}))
    dirs=("${intersected[@]+"${intersected[@]}"}")

    if [[ ${#dirs[@]} -eq 0 ]]; then
      local mode="uncommitted"
      [[ -n "$changed_base" ]] && mode="vs $changed_base"
      die 1 "No directories have changes ($mode). All $total_found directories were unchanged."
    fi

    log_info "Found $total_found directories, ${#dirs[@]} with changes ($skipped_changed unchanged)"
    total_found=${#dirs[@]}
  fi

  # Apply filters if any specified
  if [[ ${#filter_files[@]} -gt 0 || ${#filter_branches[@]} -gt 0 ]]; then
    local filtered_dirs=()
    local filter_args=("${filter_files[@]+"${filter_files[@]}"}" "__BRANCHES__" "${filter_branches[@]+"${filter_branches[@]}"}")

    for dir in "${dirs[@]+"${dirs[@]}"}"; do
      if check_all_filters "$dir" "${filter_args[@]}"; then
        filtered_dirs+=("$dir")
      fi
    done

    local skipped=$((total_found - ${#filtered_dirs[@]}))
    dirs=("${filtered_dirs[@]+"${filtered_dirs[@]}"}")

    if [[ ${#dirs[@]} -eq 0 ]]; then
      local filter_desc=""
      [[ ${#filter_files[@]} -gt 0 ]] && filter_desc="has-file: ${filter_files[*]}"
      [[ ${#filter_branches[@]} -gt 0 ]] && filter_desc="${filter_desc:+$filter_desc, }branch: ${filter_branches[*]}"
      die 1 "No directories passed filters ($filter_desc). All $total_found directories were skipped."
    fi

    log_info "Found $total_found directories, $skipped skipped by filters"
  else
    log_info "Found ${#dirs[@]} directories"
  fi

  # Interactive TUI selection
  if [[ "$interactive" == "true" ]]; then
    local selected=()
    while IFS= read -r sel; do
      [[ -n "$sel" ]] && selected+=("$sel")
    done < <(tui_select_dirs "${dirs[@]+"${dirs[@]}"}")

    if [[ ${#selected[@]} -eq 0 ]]; then
      die 1 "No directories selected."
    fi

    dirs=("${selected[@]+"${selected[@]}"}")
    log_info "Selected ${#dirs[@]} directories"
  fi

  # Limit panes
  if [[ ${#dirs[@]} -gt $max_panes ]]; then
    log_warn "Limiting to $max_panes panes (found ${#dirs[@]})"
    dirs=("${dirs[@]:0:$max_panes}")
  fi

  # Session name
  local session_name=""
  if [[ -n "${BROADSIDE_SESSION:-}" ]]; then
    session_name="$BROADSIDE_SESSION"
  else
    local base_name
    base_name=$(basename "$target_dir")
    session_name="${SESSION_PREFIX}-${base_name}"
  fi

  # Dry-run: show what would happen and exit
  if is_dry_run; then
    log_dry_run "Would create session '$session_name' with ${#dirs[@]} panes"
    log_dry_run "Provider: $provider, Model: ${model:-none}, Sync: $sync"
    for dir in "${dirs[@]+"${dirs[@]}"}"; do
      log_dry_run "  Pane: $(basename "$dir") ($dir)"
    done
    # Same closing banner pipeline and recipe print. Without it the only
    # preview-only wording came from the missing-provider warning above, so a
    # machine that already has the provider installed got no explicit signal
    # that nothing ran.
    echo ""
    log_warn "Preview only - nothing was executed. Re-run without --dry-run to launch."
    return 0
  fi

  # Kill existing session if present
  tmux kill-session -t "$session_name" 2>/dev/null || true

  # Build provider command with model (unless panes-only)
  local provider_cmd=""
  if ! $panes_only; then
    provider_cmd="$(build_provider_command "$provider" "$model")" || die 1 "Failed to build provider command."
  fi

  # Build environment flags for tmux (pass through auth tokens)
  local env_flags=""
  [[ -n "${CLAUDE_CODE_OAUTH_TOKEN:-}" ]] && env_flags="-e CLAUDE_CODE_OAUTH_TOKEN=$CLAUDE_CODE_OAUTH_TOKEN"
  [[ -n "${ANTHROPIC_API_KEY:-}" ]] && env_flags="$env_flags -e ANTHROPIC_API_KEY=$ANTHROPIC_API_KEY"

  # Create session with first directory
  local first_dir="${dirs[0]}"
  log_verbose "Creating session in: $first_dir"
  if $panes_only; then
    # shellcheck disable=SC2086
    tmux new-session -d -s "$session_name" -c "$first_dir" $env_flags
  else
    # shellcheck disable=SC2086
    tmux new-session -d -s "$session_name" -c "$first_dir" $env_flags "$provider_cmd"
  fi

  # Add panes for remaining directories
  for ((i = 1; i < ${#dirs[@]}; i++)); do
    local dir="${dirs[$i]}"
    log_verbose "Adding pane: $dir"
    if $panes_only; then
      # shellcheck disable=SC2086
      tmux split-window -t "$session_name" -c "$dir" $env_flags
    else
      # shellcheck disable=SC2086
      tmux split-window -t "$session_name" -c "$dir" $env_flags "$provider_cmd"
    fi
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
  "directories": $(printf '%s\n' "${dirs[@]+"${dirs[@]}"}" | jq -R . | jq -s .),
  "sync": $sync,
  "created": "$(date -Iseconds)"
}
EOF

  emit_event_kv "session.created" "dirs" "${#dirs[@]}" "model" "$model" "provider" "$provider" "session" "$session_name"
  metrics_record_session_start "$session_name" "${#dirs[@]}"

  # Output
  log_success "Created session '${CYAN}$session_name${NC}' with ${#dirs[@]} panes"
  echo ""
  echo -e "  ${DIM}Provider:${NC} $provider"
  if [[ -n "$model" ]]; then
    echo -e "  ${DIM}Model:${NC}    $model"
  else
    echo -e "  ${DIM}Model:${NC}    -"
  fi
  echo -e "  ${DIM}Sync:${NC}     $( $sync && echo 'ON (commands go to all panes)' || echo 'OFF' )"
  echo ""
  echo -e "  ${DIM}Directories:${NC}"
  for dir in "${dirs[@]+"${dirs[@]}"}"; do
    echo -e "    ${DIM}•${NC} $(basename "$dir")"
  done
  echo ""

  if $attach; then
    log_info "Attaching to session..."
    echo -e "  ${DIM}Tip: Use 'broadside broadcast \"your prompt\"' to send to all panes${NC}"
    echo ""
    sleep 1
    tmux_attach_or_switch "$session_name"
  else
    if [[ -n "${TMUX:-}" ]]; then
      echo -e "Switch with: ${BOLD}tmux switch-client -t $session_name${NC}"
    else
      echo -e "Attach with: ${BOLD}tmux attach -t $session_name${NC}"
    fi
  fi
}
