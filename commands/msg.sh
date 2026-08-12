#!/bin/bash
# broadside msg - Simple file-based message bus

cmd_msg_usage() {
  cat <<EOF
${BOLD}broadside msg${NC} - Publish and subscribe to message topics

${BOLD}USAGE${NC}
  broadside msg publish --topic <name> --text <message>
  broadside msg subscribe --topic <name>

${BOLD}COMMANDS${NC}
  publish              Publish a message to a topic
  subscribe            Read messages for a topic

${BOLD}FLAGS${NC}
  --topic <name>       Topic name (discoveries|errors|requests|completions)
  --text <message>     Message text (publish only)
  --ttl <seconds>      Override message TTL (default: 86400)
  -h, --help           Show this help

${BOLD}NOTES${NC}
  • Messages are stored in: ~/.config/broadside/message-bus/<topic>/
  • TTL can be set via BROADSIDE_MSG_TTL_SECONDS
  • Sender defaults to TMUX_PANE or "manual" when outside tmux
EOF
}

_msg_default_ttl() {
  echo "${BROADSIDE_MSG_TTL_SECONDS:-86400}"
}

_msg_topic_valid() {
  local topic=$1
  case "$topic" in
    discoveries|errors|requests|completions) return 0 ;;
    *) return 1 ;;
  esac
}

_msg_sender_id() {
  local sender="${BROADSIDE_MSG_SENDER:-${TMUX_PANE:-manual}}"
  sender="${sender#%}"
  sender="$(echo "$sender" | tr -cd '[:alnum:]_-')"
  [[ -n "$sender" ]] || sender="manual"
  echo "$sender"
}

_msg_get_mtime() {
  local file=$1
  if stat -f %m "$file" >/dev/null 2>&1; then
    stat -f %m "$file"
  else
    stat -c %Y "$file"
  fi
}

_msg_gc_topic() {
  local topic=$1
  local ttl=$2
  local topic_dir="$MESSAGE_BUS_DIR/$topic"

  [[ -d "$topic_dir" ]] || return 0

  local now
  now=$(date -u +%s)

  local file
  for file in "$topic_dir"/*.txt; do
    [[ -f "$file" ]] || continue
    local mtime
    mtime=$(_msg_get_mtime "$file")
    if (( now - mtime > ttl )); then
      rm -f "$file"
    fi
  done
}

cmd_msg_publish() {
  local topic=""
  local text=""
  local ttl
  ttl="$(_msg_default_ttl)"

  while [[ $# -gt 0 ]]; do
    case $1 in
      --topic)
        [[ $# -ge 2 ]] || die 2 "Missing value for $1"
        topic="$2"
        shift 2
        ;;
      --text)
        [[ $# -ge 2 ]] || die 2 "Missing value for $1"
        text="$2"
        shift 2
        ;;
      --ttl)
        [[ $# -ge 2 ]] || die 2 "Missing value for $1"
        ttl="$2"
        shift 2
        ;;
      -h|--help)
        cmd_msg_usage
        exit 0
        ;;
      *)
        die 2 "Unknown flag: $1. Run 'broadside msg --help' for usage."
        ;;
    esac
  done

  if [[ -z "$topic" ]]; then
    die 2 "Missing --topic. Run 'broadside msg --help' for usage."
  fi
  if ! _msg_topic_valid "$topic"; then
    die 2 "Invalid topic: $topic. Use discoveries|errors|requests|completions."
  fi

  if [[ -z "$text" ]] && [[ ! -t 0 ]]; then
    text="$(cat)"
  fi

  if [[ -z "$text" ]]; then
    die 2 "Missing --text. Run 'broadside msg --help' for usage."
  fi

  ensure_config_dir
  mkdir -p "$MESSAGE_BUS_DIR/$topic"

  _msg_gc_topic "$topic" "$ttl"

  local timestamp
  timestamp=$(date -u +"%Y%m%dT%H%M%SZ")
  local sender
  sender="$(_msg_sender_id)"
  local message_file="$MESSAGE_BUS_DIR/$topic/${timestamp}-${sender}.txt"

  printf '%s\n' "$text" > "$message_file"
  log_success "Published to $topic"
}

cmd_msg_subscribe() {
  local topic=""
  local ttl
  ttl="$(_msg_default_ttl)"

  while [[ $# -gt 0 ]]; do
    case $1 in
      --topic)
        [[ $# -ge 2 ]] || die 2 "Missing value for $1"
        topic="$2"
        shift 2
        ;;
      --ttl)
        [[ $# -ge 2 ]] || die 2 "Missing value for $1"
        ttl="$2"
        shift 2
        ;;
      -h|--help)
        cmd_msg_usage
        exit 0
        ;;
      *)
        die 2 "Unknown flag: $1. Run 'broadside msg --help' for usage."
        ;;
    esac
  done

  if [[ -z "$topic" ]]; then
    die 2 "Missing --topic. Run 'broadside msg --help' for usage."
  fi
  if ! _msg_topic_valid "$topic"; then
    die 2 "Invalid topic: $topic. Use discoveries|errors|requests|completions."
  fi

  local topic_dir="$MESSAGE_BUS_DIR/$topic"
  if [[ ! -d "$topic_dir" ]]; then
    return 0
  fi

  _msg_gc_topic "$topic" "$ttl"

  local files=()
  local file
  for file in "$topic_dir"/*.txt; do
    [[ -f "$file" ]] || continue
    files+=("$file")
  done

  if [[ ${#files[@]} -eq 0 ]]; then
    return 0
  fi

  local sorted=()
  while IFS= read -r file; do
    [[ -n "$file" ]] && sorted+=("$file")
  done < <(printf '%s\n' "${files[@]+"${files[@]}"}" | sort)

  for file in "${sorted[@]+"${sorted[@]}"}"; do
    local name
    name=$(basename "$file")
    local timestamp="${name%%-*}"
    local sender="${name#*-}"
    sender="${sender%.txt}"
    echo "[$timestamp] $sender"
    cat "$file"
    echo ""
  done
}

cmd_msg() {
  local subcmd=${1:-}
  shift || true

  case "$subcmd" in
    publish)
      cmd_msg_publish "$@"
      ;;
    subscribe)
      cmd_msg_subscribe "$@"
      ;;
    -h|--help|"")
      cmd_msg_usage
      ;;
    *)
      die 2 "Unknown subcommand: $subcmd. Run 'broadside msg --help' for usage."
      ;;
  esac
}
