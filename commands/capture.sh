#!/bin/bash
# wizard capture - Capture output from all panes

cmd_capture_usage() {
  cat <<EOF
${BOLD}wizard capture${NC} - Capture output from all Claude panes

${BOLD}USAGE${NC}
  wizard capture [flags]

${BOLD}FLAGS${NC}
  -o, --output <dir>   Output directory (default: ./wizard-output/<timestamp>)
  -l, --lines <n>      Lines of scrollback to capture (default: 1000)
  --watch              Continuously capture (every 5s)
  --stdout             Print to stdout instead of files
  --json               Output as JSON (implies --stdout)
  -h, --help           Show this help

${BOLD}EXAMPLES${NC}
  wizard capture                       # Capture to ./wizard-output/
  wizard capture -o ./results          # Capture to ./results/
  wizard capture --stdout              # Print all output to terminal
  wizard capture --json                # Output as JSON array
  wizard capture --watch               # Continuous capture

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

# Escape string for JSON (fallback when jq not available)
json_escape_string() {
  local s="$1"
  s="${s//\\/\\\\}"      # backslash
  s="${s//\"/\\\"}"      # double quote
  s="${s//$'\n'/\\n}"    # newline
  s="${s//$'\r'/\\r}"    # carriage return
  s="${s//$'\t'/\\t}"    # tab
  printf '%s' "$s"
}

# Build JSON object for a pane
build_pane_json() {
  local dir="$1"
  local status="$2"
  local output="$3"

  if command -v jq &>/dev/null; then
    jq -n \
      --arg dir "$dir" \
      --arg status "$status" \
      --arg output "$output" \
      '{"dir": $dir, "status": $status, "output": $output}'
  else
    local escaped_output
    escaped_output=$(json_escape_string "$output")
    printf '{"dir": "%s", "status": "%s", "output": "%s"}' "$dir" "$status" "$escaped_output"
  fi
}

cmd_capture() {
  local output_dir=""
  local lines=1000
  local watch=false
  local to_stdout=false
  local json_output=false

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
      -*)
        die 2 "Unknown flag: $1. Run 'wizard capture --help' for usage."
        ;;
      *)
        shift
        ;;
    esac
  done

  require_wizard_session
  local session
  session=$(get_wizard_session)

  # Set default output dir
  if [[ -z "$output_dir" ]] && [[ "$to_stdout" != "true" ]]; then
    output_dir="./wizard-output/$(date +%Y%m%d-%H%M%S)"
  fi

  # Create output dir
  if [[ "$to_stdout" != "true" ]]; then
    mkdir -p "$output_dir"
  fi

  do_capture() {
    local panes
    panes=$(tmux list-panes -t "$session" -F '#{pane_id}|#{pane_current_path}')

    local count=0
    local json_items=()

    while IFS='|' read -r pane_id pane_path; do
      local dir_name
      dir_name=$(basename "$pane_path")
      local pane_output
      pane_output=$(tmux capture-pane -t "$pane_id" -p -S -"$lines")

      if [[ "$json_output" == "true" ]]; then
        local item
        item=$(build_pane_json "$pane_path" "success" "$pane_output")
        json_items+=("$item")
        ((count++))
      elif [[ "$to_stdout" == "true" ]]; then
        echo "═══════════════════════════════════════════════════════════════"
        echo "PANE: $dir_name ($pane_path)"
        echo "═══════════════════════════════════════════════════════════════"
        echo "$pane_output"
        echo ""
      else
        local outfile="$output_dir/${dir_name}.txt"
        {
          echo "# Wizard Capture"
          echo "# Directory: $pane_path"
          echo "# Captured: $(date -Iseconds)"
          echo "# Session: $session"
          echo "#"
          echo ""
          echo "$pane_output"
        } > "$outfile"
        ((count++))
      fi
    done <<< "$panes"

    if [[ "$json_output" == "true" ]]; then
      # Output JSON array
      if command -v jq &>/dev/null; then
        printf '%s\n' "${json_items[@]}" | jq -s '.'
      else
        local first=true
        printf '['
        for item in "${json_items[@]}"; do
          if [[ "$first" == "true" ]]; then
            first=false
          else
            printf ','
          fi
          printf '%s' "$item"
        done
        printf ']\n'
      fi
    elif [[ "$to_stdout" != "true" ]]; then
      log_success "Captured $count panes to $output_dir/"
    fi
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
    echo -e "  ${DIM}Aggregate:${NC}   wizard aggregate -o $output_dir"
  fi
}
