#!/bin/bash
# broadside escalations - List and view escalations

cmd_escalations_usage() {
  cat <<EOF
${BOLD}broadside escalations${NC} - List and view escalations

${BOLD}USAGE${NC}
  broadside escalations [list|show] [args]

${BOLD}FLAGS${NC}
  --last <n>           Limit list to N entries (default: 10)
  --file <path>        Show a specific escalation file
  -h, --help           Show this help
EOF
}

cmd_escalations_list() {
  local last=10
  while [[ $# -gt 0 ]]; do
    case $1 in
      --last)
        [[ $# -ge 2 ]] || die 2 "Missing value for $1"
        last="$2"
        shift 2
        ;;
      -h|--help)
        cmd_escalations_usage
        exit 0
        ;;
      *)
        die 2 "Unknown flag: $1. Run 'broadside escalations --help' for usage."
        ;;
    esac
  done
  escalations_list "$last"
}

cmd_escalations_show() {
  local file=""
  while [[ $# -gt 0 ]]; do
    case $1 in
      --file)
        [[ $# -ge 2 ]] || die 2 "Missing value for $1"
        file="$2"
        shift 2
        ;;
      -h|--help)
        cmd_escalations_usage
        exit 0
        ;;
      *)
        if [[ -z "$file" ]]; then
          file="$1"
          shift
        else
          die 2 "Unknown flag: $1. Run 'broadside escalations --help' for usage."
        fi
        ;;
    esac
  done

  [[ -n "$file" ]] || die 2 "Provide --file <path> or filename."
  escalations_show "$file"
}

cmd_escalations() {
  local subcmd="list"
  if [[ $# -gt 0 ]]; then
    case $1 in
      list|show)
        subcmd="$1"
        shift
        ;;
      -h|--help)
        cmd_escalations_usage
        exit 0
        ;;
    esac
  fi

  case "$subcmd" in
    list)
      cmd_escalations_list "$@"
      ;;
    show)
      cmd_escalations_show "$@"
      ;;
    *)
      die 2 "Unknown escalations command: $subcmd. Run 'broadside escalations --help' for usage."
      ;;
  esac
}
