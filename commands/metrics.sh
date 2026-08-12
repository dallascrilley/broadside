#!/bin/bash
# broadside metrics - Display and export metrics

cmd_metrics_usage() {
  cat <<EOF
${BOLD}broadside metrics${NC} - Show metrics for broadside sessions

${BOLD}USAGE${NC}
  broadside metrics [flags]

${BOLD}FLAGS${NC}
  --json               Output raw metrics JSON
  --last <n>           Show last N recipe runs (default: 10)
  -h, --help           Show this help
EOF
}

cmd_metrics() {
  local json=false
  local last=10

  while [[ $# -gt 0 ]]; do
    case $1 in
      --json)
        json=true
        shift
        ;;
      --last)
        [[ $# -ge 2 ]] || die 2 "Missing value for $1"
        last="$2"
        shift 2
        ;;
      -h|--help)
        cmd_metrics_usage
        exit 0
        ;;
      *)
        die 2 "Unknown flag: $1. Run 'broadside metrics --help' for usage."
        ;;
    esac
  done

  metrics_init

  if [[ "$json" == "true" ]]; then
    cat "$METRICS_FILE"
    return 0
  fi

  local last_session
  last_session=$(jq -r '.last_session // empty' "$METRICS_FILE")

  echo -e "${BOLD}Metrics${NC}"
  echo ""

  if [[ -n "$last_session" ]]; then
    local started_at total_runtime pane_count
    started_at=$(jq -r --arg s "$last_session" '.sessions[$s].started_at // "-"' "$METRICS_FILE")
    # total_runtime_sec is only written when a `broadside wait` observes the
    # session finish, so it is genuinely absent for a session that is still
    # running or was never waited on. Say that instead of printing "-s".
    total_runtime=$(jq -r --arg s "$last_session" '.sessions[$s].total_runtime_sec // empty' "$METRICS_FILE")
    pane_count=$(jq -r --arg s "$last_session" '.sessions[$s].pane_count // "-"' "$METRICS_FILE")

    echo -e "${BOLD}Last Session${NC}"
    echo -e "  ${DIM}Session:${NC} $last_session"
    echo -e "  ${DIM}Started:${NC} $started_at"
    echo -e "  ${DIM}Panes:${NC}   $pane_count"
    if [[ -n "$total_runtime" ]]; then
      echo -e "  ${DIM}Runtime:${NC} ${total_runtime}s"
    else
      echo -e "  ${DIM}Runtime:${NC} (not recorded yet - run 'broadside wait')"
    fi

    echo -e "  ${DIM}Pane Idle Times:${NC}"
    local pane_lines
    pane_lines=$(jq -r --arg s "$last_session" \
      '.sessions[$s].pane_idle // {} | to_entries | map("    \(.key): \(.value.elapsed_sec)s") | .[]' \
      "$METRICS_FILE")
    if [[ -n "$pane_lines" ]]; then
      echo "$pane_lines"
    else
      echo "    (none recorded)"
    fi
    echo ""
  fi

  echo -e "${BOLD}Recipe Runs (last ${last})${NC}"
  local recipe_lines
  recipe_lines=$(jq -r --argjson last "$last" \
    '.recipes | reverse | .[:$last] | map("[\(.started_at)] \(.name) - \(.duration_sec)s - " + (if .success then "success" else "failure" end)) | .[]' \
    "$METRICS_FILE")
  if [[ -n "$recipe_lines" ]]; then
    echo "$recipe_lines"
  else
    echo "  (none recorded)"
  fi
  echo ""
}
