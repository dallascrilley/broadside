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
  -h, --help           Show this help

${BOLD}EXAMPLES${NC}
  wizard capture                       # Capture to ./wizard-output/
  wizard capture -o ./results          # Capture to ./results/
  wizard capture --stdout              # Print all output to terminal
  wizard capture --watch               # Continuous capture

${BOLD}OUTPUT${NC}
  Creates one file per pane: <directory-name>.txt
  Each file includes:
    - Pane metadata (directory, timestamp)
    - Full scrollback buffer
EOF
}

cmd_capture() {
  local output_dir=""
  local lines=1000
  local watch=false
  local to_stdout=false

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
    while IFS='|' read -r pane_id pane_path; do
      local dir_name
      dir_name=$(basename "$pane_path")

      if [[ "$to_stdout" == "true" ]]; then
        echo "═══════════════════════════════════════════════════════════════"
        echo "PANE: $dir_name ($pane_path)"
        echo "═══════════════════════════════════════════════════════════════"
        tmux capture-pane -t "$pane_id" -p -S -"$lines"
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
          tmux capture-pane -t "$pane_id" -p -S -"$lines"
        } > "$outfile"
        ((count++))
      fi
    done <<< "$panes"

    if [[ "$to_stdout" != "true" ]]; then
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
