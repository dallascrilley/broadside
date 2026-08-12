#!/bin/bash
# broadside capture - Capture output from all panes

cmd_capture_usage() {
  cat <<EOF
${BOLD}broadside capture${NC} - Capture output from all Claude panes

${BOLD}USAGE${NC}
  broadside capture [flags]

${BOLD}FLAGS${NC}
  -o, --output <dir>   Output directory (default: ./broadside-output/<timestamp>)
  -l, --lines <n>      Lines of scrollback to capture (default: 1000)
  --watch              Continuously capture (every 5s)
  --stdout             Print to stdout instead of files
  --json               Output as JSON (implies --stdout)
  --retries <n>        Retry failed captures up to n times (backoff: 1s, 2s, 4s)
  -h, --help           Show this help

${BOLD}EXAMPLES${NC}
  broadside capture                       # Capture to ./broadside-output/
  broadside capture -o ./results          # Capture to ./results/
  broadside capture --stdout              # Print all output to terminal
  broadside capture --json                # Output as JSON array
  broadside capture --watch               # Continuous capture

${BOLD}OUTPUT${NC}
  Creates one file per pane: <directory-name>.txt
  Each file includes:
    - Pane metadata (directory, timestamp)
    - Full scrollback buffer

${BOLD}JSON OUTPUT${NC}
  When using --json, outputs:
    [ { "dir": "/path", "status": "success", "output": "..." }, ... ]
EOF
}

cmd_capture() {
  local output_dir=""
  local lines=1000
  local watch=false
  local to_stdout=false
  local json_output=false
  local retries=0

  # Parse flags
  while [[ $# -gt 0 ]]; do
    case $1 in
      -h|--help)
        cmd_capture_usage
        exit 0
        ;;
      -o|--output)
        output_dir="$2"
        shift 2
        ;;
      -l|--lines)
        lines="$2"
        shift 2
        ;;
      --watch)
        watch=true
        shift
        ;;
      --stdout)
        to_stdout=true
        shift
        ;;
      --json)
        json_output=true
        to_stdout=true  # JSON implies stdout
        shift
        ;;
      --retries)
        [[ $# -ge 2 ]] || die 2 "Missing value for $1"
        retries="$2"
        shift 2
        ;;
      -*)
        die 2 "Unknown flag: $1. Run 'broadside capture --help' for usage."
        ;;
      *)
        shift
        ;;
    esac
  done

  require_broadside_session
  local session
  session=$(get_broadside_session)

  # Set default output dir
  if [[ -z "$output_dir" ]] && [[ "$to_stdout" != "true" ]]; then
    output_dir="./broadside-output/$(date +%Y%m%d-%H%M%S)"
  fi

  # Create output dir
  if [[ "$to_stdout" != "true" ]]; then
    mkdir -p "$output_dir"
  fi

  do_capture() {
    local panes
    panes=$(tmux list-panes -t "$session" -F '#{pane_id}|#{pane_current_path}')

    local count=0
    local success_count=0
    local failure_count=0
    local json_items=()

    while IFS='|' read -r pane_id pane_path; do
      local dir_name
      dir_name=$(basename "$pane_path")
      local pane_output
      local capture_status="success"

      # shellcheck disable=SC2329
      _try_capture() {
        pane_output=$(tmux capture-pane -t "$1" -p -S -"$2" 2>/dev/null)
        [[ -n "$pane_output" ]]
      }

      if [[ "$retries" -gt 0 ]]; then
        if ! retry_with_backoff "$retries" 1 2 _try_capture "$pane_id" "$lines"; then
          capture_status="failed"
          pane_output=""
          log_error "Failed to capture pane $dir_name after $retries retries"
        fi
      else
        pane_output=$(tmux capture-pane -t "$pane_id" -p -S -"$lines")
      fi

      local classification="unknown"
      if [[ -n "$pane_output" ]]; then
        classification=$(metrics_classify_output "$pane_output")
        if [[ "$classification" == "success" ]]; then
          success_count=$((success_count + 1))
        elif [[ "$classification" == "failure" ]]; then
          failure_count=$((failure_count + 1))
        fi
      fi

      if [[ "$json_output" == "true" ]]; then
        local item
        item=$(build_json_object "$pane_path" "$capture_status" "$pane_output")
        json_items+=("$item")
        count=$((count + 1))
      elif [[ "$to_stdout" == "true" ]]; then
        echo "═══════════════════════════════════════════════════════════════"
        echo "PANE: $dir_name ($pane_path)"
        echo "═══════════════════════════════════════════════════════════════"
        echo "$pane_output"
        echo ""
      else
        local outfile="$output_dir/${dir_name}.txt"
        {
          echo "# Broadside Capture"
          echo "# Directory: $pane_path"
          echo "# Captured: $(date -Iseconds)"
          echo "# Session: $session"
          echo "#"
          echo ""
          echo "$pane_output"
        } > "$outfile"
        count=$((count + 1))
      fi
    done <<< "$panes"

    if [[ "$success_count" -gt 0 || "$failure_count" -gt 0 ]]; then
      metrics_record_capture_counts "$success_count" "$failure_count"
    fi

    if [[ "$json_output" == "true" ]]; then
      output_json_array "${json_items[@]+"${json_items[@]}"}"
    elif [[ "$to_stdout" != "true" ]]; then
      log_success "Captured $count panes to $output_dir/"
    fi
    emit_event_kv "capture.completed" "panes" "$count" "output_dir" "${output_dir:-stdout}"
  }

  if [[ "$watch" == "true" ]]; then
    log_info "Watching panes (Ctrl-C to stop)..."
    while true; do
      do_capture
      sleep 5
    done
  else
    do_capture
  fi

  if [[ "$to_stdout" != "true" ]]; then
    echo ""
    echo -e "  ${DIM}View outputs:${NC} ls $output_dir/"
    echo -e "  ${DIM}Aggregate:${NC}   broadside aggregate -i $output_dir"
  fi
}
