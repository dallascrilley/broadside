#!/bin/bash
# broadside inject - Send context to specific panes

cmd_inject_usage() {
  cat <<EOF
${BOLD}broadside inject${NC} - Send context to specific panes

${BOLD}USAGE${NC}
  broadside inject --pane <n> --text <message>
  broadside inject --pane <n> --file <path>
  broadside inject --all --text <message>
  cat context.txt | broadside inject --pane 2

${BOLD}FLAGS${NC}
  --pane <n>          Target pane index (1-based)
  --all               Send to all panes
  --file <path>       Read context from file
  --text <message>    Context text
  -h, --help          Show this help
EOF
}

_inject_read_payload() {
  local file=$1
  local text=$2

  if [[ -n "$file" ]]; then
    [[ -f "$file" ]] || die 1 "File not found: $file"
    cat "$file"
    return
  fi

  if [[ -n "$text" ]]; then
    printf '%s' "$text"
    return
  fi

  if [[ ! -t 0 ]]; then
    cat
    return
  fi

  echo ""
}

_inject_prefix() {
  local content=$1
  printf 'Context from coordinator:\n%s' "$content"
}

_inject_send_to_pane() {
  local pane_id=$1
  local payload=$2
  tmux send-keys -t "$pane_id" "$payload" Enter
}

cmd_inject() {
  local pane_index=""
  local send_all=false
  local file=""
  local text=""

  while [[ $# -gt 0 ]]; do
    case $1 in
      --pane)
        [[ $# -ge 2 ]] || die 2 "Missing value for $1"
        pane_index="$2"
        shift 2
        ;;
      --all)
        send_all=true
        shift
        ;;
      --file)
        [[ $# -ge 2 ]] || die 2 "Missing value for $1"
        file="$2"
        shift 2
        ;;
      --text)
        [[ $# -ge 2 ]] || die 2 "Missing value for $1"
        text="$2"
        shift 2
        ;;
      -h|--help)
        cmd_inject_usage
        exit 0
        ;;
      *)
        die 2 "Unknown flag: $1. Run 'broadside inject --help' for usage."
        ;;
    esac
  done

  if [[ "$send_all" != "true" && -z "$pane_index" ]]; then
    die 2 "Provide --pane <n> or --all."
  fi
  if [[ "$send_all" == "true" && -n "$pane_index" ]]; then
    die 2 "Use either --pane or --all, not both."
  fi

  local payload
  payload=$(_inject_read_payload "$file" "$text")
  if [[ -z "$payload" ]]; then
    die 2 "No context provided. Use --text, --file, or stdin."
  fi
  payload=$(_inject_prefix "$payload")

  require_broadside_session
  local session
  session=$(get_broadside_session)

  local panes=()
  while IFS= read -r pane; do
    [[ -n "$pane" ]] && panes+=("$pane")
  done < <(tmux list-panes -t "$session" -F '#{pane_id}')

  if [[ ${#panes[@]} -eq 0 ]]; then
    die 1 "No panes found in session."
  fi

  if [[ "$send_all" == "true" ]]; then
    local sync_was_on
    sync_was_on=$(tmux show-window-options -t "$session" -v synchronize-panes 2>/dev/null || echo "off")
    tmux setw -t "$session" synchronize-panes off 2>/dev/null

    local pane_id
    for pane_id in "${panes[@]+"${panes[@]}"}"; do
      _inject_send_to_pane "$pane_id" "$payload"
    done

    if [[ "$sync_was_on" == "on" ]]; then
      tmux setw -t "$session" synchronize-panes on 2>/dev/null
    fi
    log_success "Injected context to all panes"
    return 0
  fi

  if ! [[ "$pane_index" =~ ^[0-9]+$ ]]; then
    die 2 "Invalid pane index: $pane_index"
  fi
  local idx=$((pane_index - 1))
  if [[ $idx -lt 0 || $idx -ge ${#panes[@]} ]]; then
    die 2 "Pane index out of range. Found ${#panes[@]} panes."
  fi

  _inject_send_to_pane "${panes[$idx]}" "$payload"
  log_success "Injected context to pane $pane_index"
}
