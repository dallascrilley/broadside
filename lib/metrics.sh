#!/bin/bash
# Metrics helpers

metrics_init() {
  ensure_config_dir
  if [[ ! -f "$METRICS_FILE" ]]; then
    cat > "$METRICS_FILE" <<'EOF'
{"sessions":{},"recipes":[],"captures":{"success":0,"failure":0},"last_capture":null,"last_session":""}
EOF
  fi
}

_metrics_update() {
  local jq_filter=$1
  shift
  local tmp
  tmp=$(mktemp)
  jq "$jq_filter" "$@" "$METRICS_FILE" > "$tmp" && mv "$tmp" "$METRICS_FILE"
}

metrics_record_session_start() {
  local session=$1
  local pane_count=$2
  local started_at
  started_at=$(date -u -Iseconds)
  metrics_init
  _metrics_update \
    --arg session "$session" \
    --arg started "$started_at" \
    --arg panes "$pane_count" \
    '.
      | .last_session=$session
      | .sessions[$session].started_at=$started
      | .sessions[$session].pane_count=($panes|tonumber)
    '
}

metrics_get_session_start() {
  local session=$1
  metrics_init
  jq -r --arg session "$session" '.sessions[$session].started_at // empty' "$METRICS_FILE"
}

metrics_has_pane_idle() {
  local session=$1
  local pane_id=$2
  metrics_init
  jq -e --arg session "$session" --arg pane "$pane_id" \
    '.sessions[$session].pane_idle[$pane] != null' "$METRICS_FILE" >/dev/null 2>&1
}

metrics_record_pane_idle() {
  local session=$1
  local pane_id=$2
  local elapsed_sec=$3
  local idle_at
  idle_at=$(date -u -Iseconds)
  metrics_init
  _metrics_update \
    --arg session "$session" \
    --arg pane "$pane_id" \
    --arg idle_at "$idle_at" \
    --arg elapsed "$elapsed_sec" \
    '.
      | .sessions[$session].pane_idle[$pane] = {"idle_at": $idle_at, "elapsed_sec": ($elapsed|tonumber)}
    '
}

metrics_record_session_total() {
  local session=$1
  local total_sec=$2
  metrics_init
  _metrics_update \
    --arg session "$session" \
    --arg total "$total_sec" \
    '.
      | .sessions[$session].total_runtime_sec = ($total|tonumber)
    '
}

metrics_record_capture_counts() {
  local success=$1
  local failure=$2
  local now
  now=$(date -u -Iseconds)
  metrics_init
  _metrics_update \
    --arg success "$success" \
    --arg failure "$failure" \
    --arg now "$now" \
    '.
      | .captures.success += ($success|tonumber)
      | .captures.failure += ($failure|tonumber)
      | .last_capture = {"timestamp": $now, "success": ($success|tonumber), "failure": ($failure|tonumber), "total": (($success|tonumber)+($failure|tonumber))}
    '
}

metrics_record_recipe_run() {
  local name=$1
  local started_at=$2
  local ended_at=$3
  local duration_sec=$4
  local success=$5
  metrics_init
  _metrics_update \
    --arg name "$name" \
    --arg started "$started_at" \
    --arg ended "$ended_at" \
    --arg duration "$duration_sec" \
    --arg success "$success" \
    '.
      | .recipes += [{"name": $name, "started_at": $started, "ended_at": $ended, "duration_sec": ($duration|tonumber), "success": ($success|test("true"))}]
    '
}

metrics_get_last_capture_failure() {
  metrics_init
  jq -r '.last_capture.failure // 0' "$METRICS_FILE"
}

metrics_classify_output() {
  local output=$1
  local failure_pattern='(FAIL|FAILED|ERROR|EXCEPTION|TRACEBACK|PANIC|SEGFAULT)'
  local success_pattern='(SUCCESS|PASSED|COMPLETED|DONE|OK|✔|✓)'

  if echo "$output" | grep -Eiq "$failure_pattern"; then
    echo "failure"
    return
  fi
  if echo "$output" | grep -Eiq "$success_pattern"; then
    echo "success"
    return
  fi
  echo "unknown"
}
