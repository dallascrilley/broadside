#!/bin/bash
# broadside pipeline - Chain launch->broadcast->wait->capture->aggregate

cmd_pipeline_usage() {
  cat <<EOF
${BOLD}broadside pipeline${NC} - Run a complete workflow in one command

${BOLD}USAGE${NC}
  broadside pipeline [flags] <dirs...>
  broadside pipeline status

${BOLD}FLAGS${NC}
  --prompt <text>        Prompt to broadcast (required unless --prompt-file)
  --prompt-file <file>   Read prompt from file
  --template             Expand template variables in prompt
  --aggregate <format>   Aggregate results: summary, diff, concat (optional)
  --timeout <sec>        Max seconds to wait for idle (default: 300)
  --output <dir>         Capture output directory (default: ./broadside-output/<ts>)
  --on-error <mode>      Error handling: abort, continue (default: abort)
  --retries <n>          Retry failed pane operations up to n times (backoff: 1s, 2s, 4s)
  --on-complete <cmd>    Run shell command after pipeline completes
  --keep-session         Don't kill session after pipeline completes
  -p, --pattern <glob>   Directory pattern (passed to launch)
  -m, --model <model>    Model name (passed to launch)
  --codex                Use Codex provider
  --gemini               Use Gemini provider
  --opencode             Use OpenCode provider
  --no-attach            Don't attach to session (default for pipeline)
  -y, --yes              Skip confirmation
  -h, --help             Show this help

${BOLD}EXAMPLES${NC}
  broadside pipeline --prompt "Run tests" ~/projects/*
  broadside pipeline --prompt "Check for security issues" --aggregate summary
  broadside pipeline --prompt-file audit.txt --timeout 600 --output ./results
  broadside pipeline --template --prompt "Fix tests in {{basename}}" ~/repos/*
  broadside pipeline --prompt "Create README" --on-error continue --aggregate diff
  broadside pipeline --prompt "Run tests" --on-complete "curl -X POST https://hooks.example.com"

${BOLD}PIPELINE STEPS${NC}
  1. Launch panes in target directories
  2. Broadcast prompt to all panes
  3. Wait for all panes to become idle
  4. Capture output from all panes
  5. Aggregate results (if --aggregate specified)
  6. Kill session (unless --keep-session)
EOF
}

cmd_pipeline_status() {
  local json=false
  while [[ $# -gt 0 ]]; do
    case $1 in
      --json)
        json=true
        shift
        ;;
      -h|--help)
        echo "Usage: broadside pipeline status [--json]"
        exit 0
        ;;
      *)
        die 2 "Unknown flag: $1. Run 'broadside pipeline status --help' for usage."
        ;;
    esac
  done

  local status
  status=$(pipeline_status_read)
  if [[ "$json" == "true" ]]; then
    echo "$status"
    return 0
  fi

  local session
  session=$(echo "$status" | jq -r '.session // empty')
  if [[ -z "$session" ]]; then
    echo "No pipeline status found."
    return 0
  fi

  echo -e "${BOLD}Pipeline Status${NC}"
  echo -e "  ${DIM}Session:${NC} $session"
  local current
  current=$(echo "$status" | jq -r '.current | select(.!=null) | "\(.index)/\(.name) started \(.started_at)"' || true)
  if [[ -n "$current" ]]; then
    echo -e "  ${DIM}Current:${NC} $current"
  fi
  echo -e "  ${DIM}Stages:${NC}"
  echo "$status" | jq -r '.stages[]? | "    \(.index) - \(.name): \(.status) at \(.ended_at)"'
  echo ""
}

cmd_pipeline() {
  if [[ "${1:-}" == "status" ]]; then
    shift
    cmd_pipeline_status "$@"
    return 0
  fi
  local prompt=""
  local prompt_file=""
  local template_mode=false
  local aggregate_format=""
  local timeout=300
  local output_dir=""
  local on_error="abort"
  local retries=0
  local keep_session=false
  local on_complete="${BROADSIDE_ON_COMPLETE:-}"

  # Launch passthrough args
  local launch_args=("--no-attach")
  local target_dirs=()

  while [[ $# -gt 0 ]]; do
    case $1 in
      -h|--help)
        cmd_pipeline_usage
        exit 0
        ;;
      --prompt)
        [[ $# -ge 2 ]] || die 2 "Missing value for $1"
        prompt="$2"
        shift 2
        ;;
      --prompt-file)
        [[ $# -ge 2 ]] || die 2 "Missing value for $1"
        prompt_file="$2"
        shift 2
        ;;
      --template)
        template_mode=true
        shift
        ;;
      --aggregate)
        [[ $# -ge 2 ]] || die 2 "Missing value for $1"
        aggregate_format="$2"
        shift 2
        ;;
      --timeout)
        [[ $# -ge 2 ]] || die 2 "Missing value for $1"
        timeout="$2"
        shift 2
        ;;
      --output)
        [[ $# -ge 2 ]] || die 2 "Missing value for $1"
        output_dir="$2"
        shift 2
        ;;
      --on-error)
        [[ $# -ge 2 ]] || die 2 "Missing value for $1"
        on_error="$2"
        shift 2
        ;;
      --retries)
        [[ $# -ge 2 ]] || die 2 "Missing value for $1"
        retries="$2"
        shift 2
        ;;
      --on-complete)
        [[ $# -ge 2 ]] || die 2 "Missing value for $1"
        on_complete="$2"
        shift 2
        ;;
      --keep-session)
        keep_session=true
        shift
        ;;
      -p|--pattern)
        [[ $# -ge 2 ]] || die 2 "Missing value for $1"
        launch_args+=("--pattern" "$2")
        shift 2
        ;;
      -m|--model)
        [[ $# -ge 2 ]] || die 2 "Missing value for $1"
        launch_args+=("--model" "$2")
        shift 2
        ;;
      --codex)
        launch_args+=("--codex")
        shift
        ;;
      --gemini)
        launch_args+=("--gemini")
        shift
        ;;
      --opencode)
        launch_args+=("--opencode")
        shift
        ;;
      --no-attach)
        shift
        ;;
      -y|--yes)
        # Pipeline auto-confirms sub-commands; flag accepted for compatibility
        shift
        ;;
      -*)
        die 2 "Unknown flag: $1. Run 'broadside pipeline --help' for usage."
        ;;
      *)
        target_dirs+=("$1")
        shift
        ;;
    esac
  done

  # Validate on-error mode
  case "$on_error" in
    abort|continue) ;;
    *) die 2 "Invalid --on-error mode: $on_error. Must be abort or continue." ;;
  esac

  # Get prompt
  if [[ -n "$prompt_file" ]]; then
    [[ -f "$prompt_file" ]] || die 1 "File not found: $prompt_file"
    prompt="$(cat "$prompt_file")"
  fi
  if [[ -z "$prompt" ]]; then
    die 2 "No prompt provided. Use --prompt or --prompt-file."
  fi

  # Add target dir to launch args (use first dir or cwd)
  if [[ ${#target_dirs[@]} -gt 0 ]]; then
    launch_args+=("${target_dirs[0]}")
  fi

  local broadside_cmd=("$SCRIPT_DIR/broadside")
  [[ "$VERBOSE" == "true" ]] && broadside_cmd+=("-v")
  [[ "$QUIET" == "true" ]] && broadside_cmd+=("-q")
  [[ "$DRY_RUN" == "true" ]] && broadside_cmd+=("--dry-run")
  [[ "$BROADSIDE_EVENTS_ENABLED" != "true" ]] && broadside_cmd+=("--events-off")
  [[ -n "${BROADSIDE_SESSION:-}" ]] && broadside_cmd+=("--session" "$BROADSIDE_SESSION")
  # Forward --no-color only when the palette was cleared by the flag, not by an
  # environment the child detects for itself (NO_COLOR, TERM=dumb, non-tty).
  # Conditions must stay in sync with lib/ui.sh.
  if [[ -z "${NO_COLOR:-}" ]] && [[ "${TERM:-}" != "dumb" ]] && [[ -t 1 ]] && \
     [[ -z "$RED" && -z "$GREEN" && -z "$BLUE" ]]; then
    broadside_cmd+=("--no-color")
  fi

  _run_broadside() {
    "${broadside_cmd[@]}" "$@"
  }

  emit_event_kv "pipeline.started" "timeout" "$timeout" "on_error" "$on_error"

  local step_num=0
  local total_steps=4
  [[ -n "$aggregate_format" ]] && total_steps=5
  [[ "$keep_session" != "true" ]] && total_steps=$((total_steps + 1))

  _pipeline_step() {
    step_num=$((step_num + 1))
    echo -e "\n${BOLD}[$step_num/$total_steps]${NC} $1" >&2
  }

  _pipeline_fail() {
    emit_event_kv "pipeline.failed" "step" "$1" "error" "$2"
    if [[ "$on_error" == "abort" ]]; then
      die 1 "Pipeline failed at step: $1 ($2)"
    else
      log_warn "Step failed ($on_error mode): $1 ($2)"
    fi
  }

  # Step 1: Launch
  _pipeline_step "Launching panes..."
  if ! _run_broadside launch "${launch_args[@]}" 2>&1; then
    _pipeline_fail "launch" "Failed to create session"
    return 1
  fi

  local session
  session=$(get_broadside_session)
  [[ -n "$session" ]] || { _pipeline_fail "launch" "No session found after launch"; return 1; }

  # Step 2: Broadcast
  _pipeline_step "Broadcasting prompt..."
  local broadcast_args=("-y")
  [[ "$template_mode" == "true" ]] && broadcast_args+=("--template")
  [[ "$retries" -gt 0 ]] && broadcast_args+=("--retries" "$retries")
  broadcast_args+=("$prompt")
  if ! _run_broadside broadcast "${broadcast_args[@]}" 2>&1; then
    _pipeline_fail "broadcast" "Failed to send prompt"
  fi

  # Step 3: Wait
  _pipeline_step "Waiting for panes to become idle (timeout: ${timeout}s)..."
  if ! _run_broadside wait --timeout "$timeout" 2>&1; then
    _pipeline_fail "wait" "Timeout or panes did not become idle"
  fi

  # Step 4: Capture
  _pipeline_step "Capturing output..."
  local capture_args=()
  if [[ -n "$output_dir" ]]; then
    capture_args+=("--output" "$output_dir")
  fi
  [[ "$retries" -gt 0 ]] && capture_args+=("--retries" "$retries")
  if ! _run_broadside capture "${capture_args[@]+"${capture_args[@]}"}" 2>&1; then
    _pipeline_fail "capture" "Failed to capture output"
  fi

  # Resolve actual output dir (capture creates timestamped subdir)
  if [[ -z "$output_dir" ]]; then
    output_dir=$(find ./broadside-output -mindepth 1 -maxdepth 1 -type d 2>/dev/null | sort -r | head -1)
  fi

  # Step 5: Aggregate (optional)
  if [[ -n "$aggregate_format" ]]; then
    _pipeline_step "Aggregating results ($aggregate_format)..."
    local agg_args=("--format" "$aggregate_format")
    [[ -n "$output_dir" ]] && agg_args+=("--input" "$output_dir")
    if [[ "$aggregate_format" == "summary" ]]; then
      check_claude 2>/dev/null || {
        log_warn "Claude CLI not available, falling back to concat"
        aggregate_format="concat"
        agg_args=("--format" "concat")
        [[ -n "$output_dir" ]] && agg_args+=("--input" "$output_dir")
      }
    fi
    if ! _run_broadside aggregate "${agg_args[@]}" 2>&1; then
      _pipeline_fail "aggregate" "Failed to aggregate output"
    fi
  fi

  # Capture pane count before session may be killed
  local pane_count
  pane_count=$(tmux list-panes -t "$session" -F '#{pane_id}' 2>/dev/null | wc -l | tr -d ' ')

  # Step 6: Kill session (unless --keep-session)
  if [[ "$keep_session" != "true" ]]; then
    _pipeline_step "Cleaning up session..."
    _run_broadside kill -y 2>&1 || true
  fi

  emit_event_kv "pipeline.completed" "steps" "$step_num" "output_dir" "${output_dir:-none}"

  # Run completion callback if specified
  if [[ -n "$on_complete" ]]; then
    run_callback "$on_complete" "${session:-}" "$pane_count" "0"
  fi

  echo ""
  echo -e "${GREEN}${BOLD}Pipeline complete${NC}"
  [[ -n "$output_dir" ]] && echo -e "  ${DIM}Output:${NC} $output_dir"
  [[ "$keep_session" == "true" ]] && echo -e "  ${DIM}Session:${NC} $session (kept alive)"
}
