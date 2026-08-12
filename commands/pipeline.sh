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

  # A corrupt status file makes jq exit non-zero; under `set -e` that would end
  # the command with no output at all. Treat it as "no status" instead.
  local session=""
  session=$(echo "$status" | jq -r '.session // empty' 2>/dev/null) || session=""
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
  echo "$status" | jq -r '.stages[]? | "    \(.index) - \(.name): \(.status) at \(.ended_at)"' || true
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

  # Third argument is the exit code to propagate. It defaults to 1 (general
  # runtime error) but a step that failed for a documented reason must keep its
  # own code - a missing provider CLI is exit 3 whether you hit it through
  # `launch` or through `pipeline`.
  _pipeline_fail() {
    local step="$1"
    local reason="$2"
    local code="${3:-1}"
    [[ "$code" -ne 0 ]] || code=1
    emit_event_kv "pipeline.failed" "step" "$step" "error" "$reason"
    if [[ "$on_error" == "abort" ]]; then
      die "$code" "Pipeline failed at step: $step ($reason)"
    else
      log_warn "Step failed ($on_error mode): $step ($reason)"
    fi
  }

  # Preview steps 2..N. Called only from the --dry-run path, after step 1 has
  # already printed the launch preview.
  # shellcheck disable=SC2329
  _pipeline_dry_run_preview() {
    _pipeline_step "Broadcasting prompt..."
    log_dry_run "Would broadcast to every pane in the session launch would create:"
    local line
    while IFS= read -r line; do
      log_dry_run "    $line"
    done <<< "$(printf '%s\n' "$prompt" | head -5)"
    [[ "$(printf '%s\n' "$prompt" | wc -l | tr -d ' ')" -gt 5 ]] && log_dry_run "    ..."

    _pipeline_step "Waiting for panes to become idle (timeout: ${timeout}s)..."
    log_dry_run "Would wait up to ${timeout}s for every pane to go idle"

    _pipeline_step "Capturing output..."
    log_dry_run "Would capture pane output to ${output_dir:-./broadside-output/<timestamp>}"

    if [[ -n "$aggregate_format" ]]; then
      _pipeline_step "Aggregating results ($aggregate_format)..."
      log_dry_run "Would aggregate the captured output as '$aggregate_format'"
    fi

    if [[ "$keep_session" != "true" ]]; then
      _pipeline_step "Cleaning up session..."
      log_dry_run "Would kill the session this pipeline created"
    fi

    if [[ -n "$on_complete" ]]; then
      log_dry_run "Would run completion callback: $on_complete"
    fi

    emit_event_kv "pipeline.dry_run" "steps" "$step_num"
    echo ""
    log_warn "Preview only - nothing was executed. Re-run without --dry-run to start the pipeline."
  }

  # Step 1: Launch
  _pipeline_step "Launching panes..."
  local launch_status=0
  _run_broadside launch "${launch_args[@]}" 2>&1 || launch_status=$?
  if [[ $launch_status -ne 0 ]]; then
    _pipeline_fail "launch" "Failed to create session" "$launch_status"
    return "$launch_status"
  fi

  # --dry-run previewed the launch and deliberately created no session, so every
  # later step would either die with "no session" or act on somebody else's
  # pre-existing session. Preview the rest of the chain and stop here: nothing
  # is broadcast, `wait` never blocks for --timeout seconds, and no session is
  # touched.
  if is_dry_run; then
    _pipeline_dry_run_preview
    return 0
  fi

  # get_broadside_session returns non-zero when no session exists. Under
  # `set -e` a bare `session=$(...)` would kill the script here before the
  # check below could report anything - no message, no pipeline.failed event,
  # just exit 1. Guard the substitution so the failure stays visible.
  local session=""
  if ! session=$(get_broadside_session) || [[ -z "$session" ]]; then
    _pipeline_fail "launch" "No session found after launch"
    return 1
  fi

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

  # Resolve actual output dir (capture creates timestamped subdir).
  # `find` on a missing ./broadside-output exits non-zero, and pipefail would
  # make the whole substitution fail - under `set -e` that would kill the
  # pipeline silently. An unresolved output dir is not fatal, so absorb it.
  if [[ -z "$output_dir" ]]; then
    output_dir=$(find ./broadside-output -mindepth 1 -maxdepth 1 -type d 2>/dev/null | sort -r | head -1) || output_dir=""
  fi

  # Step 5: Aggregate (optional)
  if [[ -n "$aggregate_format" ]]; then
    _pipeline_step "Aggregating results ($aggregate_format)..."
    local agg_args=("--format" "$aggregate_format")
    [[ -n "$output_dir" ]] && agg_args+=("--input" "$output_dir")
    if [[ "$aggregate_format" == "summary" ]]; then
      # check_claude dies (exit 3) instead of returning, so it has to run in a
      # subshell - otherwise the fallback below is unreachable and a machine
      # without the Claude CLI loses the whole run at the last step.
      ( check_claude ) >/dev/null 2>&1 || {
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

  # Capture pane count before session may be killed. tmux exits non-zero when
  # the session is already gone; pipefail would turn that into a silent `set -e`
  # abort right before the completion callback, so absorb it.
  local pane_count
  pane_count=$(tmux list-panes -t "$session" -F '#{pane_id}' 2>/dev/null | wc -l | tr -d ' ') || pane_count=0
  [[ -n "$pane_count" ]] || pane_count=0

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
  # These two lines are cosmetic and conditional. As trailing `[[ ]] && ...`
  # short-circuits they leaked their own false status out as the function's
  # return value, so a fully successful run without --keep-session exited 1
  # after printing "Pipeline complete". Keep them as `if` blocks and return
  # explicitly so the exit code reflects the run, not the last banner line.
  if [[ -n "$output_dir" ]]; then
    echo -e "  ${DIM}Output:${NC} $output_dir"
  fi
  if [[ "$keep_session" == "true" ]]; then
    echo -e "  ${DIM}Session:${NC} $session (kept alive)"
  fi
  return 0
}
