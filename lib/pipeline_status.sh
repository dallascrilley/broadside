#!/bin/bash
# Pipeline status helpers

pipeline_status_init() {
  local session=$1
  local total=$2

  ensure_config_dir
  cat > "$PIPELINE_STATUS_FILE" <<EOF
{"session":"$session","total_stages":$total,"current":null,"stages":[]}
EOF
}

pipeline_status_stage_start() {
  local session=$1
  local index=$2
  local name=$3
  local total=$4
  local now
  now=$(date -u -Iseconds)

  if [[ ! -f "$PIPELINE_STATUS_FILE" ]]; then
    pipeline_status_init "$session" "$total"
  fi

  local tmp
  tmp=$(mktemp)
  jq \
    --arg session "$session" \
    --arg name "$name" \
    --arg now "$now" \
    --arg index "$index" \
    --arg total "$total" \
    '.session=$session
     | .total_stages=($total|tonumber)
     | .current={"index": ($index|tonumber), "name": $name, "started_at": $now}' \
    "$PIPELINE_STATUS_FILE" > "$tmp" && mv "$tmp" "$PIPELINE_STATUS_FILE"
}

pipeline_status_stage_end() {
  local session=$1
  local index=$2
  local name=$3
  local status=$4
  local now
  now=$(date -u -Iseconds)

  local tmp
  tmp=$(mktemp)
  jq \
    --arg session "$session" \
    --arg name "$name" \
    --arg now "$now" \
    --arg index "$index" \
    --arg status "$status" \
    '.session=$session
     | .stages += [{"index": ($index|tonumber), "name": $name, "status": $status, "ended_at": $now}]
     | .current = null' \
    "$PIPELINE_STATUS_FILE" > "$tmp" && mv "$tmp" "$PIPELINE_STATUS_FILE"
}

pipeline_status_read() {
  if [[ ! -f "$PIPELINE_STATUS_FILE" ]]; then
    echo "{}"
    return 0
  fi
  cat "$PIPELINE_STATUS_FILE"
}
