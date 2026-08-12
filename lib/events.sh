#!/bin/bash
# Structured event logging

# Rotate events file if > 10MB
_rotate_events_file() {
  [[ -f "$BROADSIDE_EVENTS_FILE" ]] || return 0
  local size
  size=$(wc -c < "$BROADSIDE_EVENTS_FILE" 2>/dev/null | tr -d ' ')
  if [[ "$size" -gt 10485760 ]]; then
    [[ -f "${BROADSIDE_EVENTS_FILE}.2" ]] && mv "${BROADSIDE_EVENTS_FILE}.2" "${BROADSIDE_EVENTS_FILE}.3"
    [[ -f "${BROADSIDE_EVENTS_FILE}.1" ]] && mv "${BROADSIDE_EVENTS_FILE}.1" "${BROADSIDE_EVENTS_FILE}.2"
    mv "$BROADSIDE_EVENTS_FILE" "${BROADSIDE_EVENTS_FILE}.1"
  fi
}

# Emit a structured JSON event to the events log
# Usage: emit_event "event.type" key1=val1 key2=val2 ...
emit_event() {
  [[ "$BROADSIDE_EVENTS_ENABLED" == "true" ]] || return 0

  local event_type="$1"
  shift

  ensure_config_dir
  _rotate_events_file

  local timestamp
  timestamp=$(date -Iseconds 2>/dev/null || date +%Y-%m-%dT%H:%M:%S%z)

  local session
  session=$(get_broadside_session 2>/dev/null || echo "")

  local jq_args=()
  jq_args+=(--arg ts "$timestamp")
  jq_args+=(--arg type "$event_type")
  jq_args+=(--arg session "${session:-none}")
  local data_expr="{"
  local first=true
  for kv in "$@"; do
    local key="${kv%%=*}"
    local val="${kv#*=}"
    jq_args+=(--arg "d_${key}" "$val")
    if [[ "$first" == "true" ]]; then
      first=false
    else
      data_expr+=","
    fi
    data_expr+="\"${key}\":\$d_${key}"
  done
  data_expr+="}"
  jq -n -c "${jq_args[@]+"${jq_args[@]}"}" \
    "{timestamp:\$ts,type:\$type,session:\$session,data:${data_expr}}" \
    >> "$BROADSIDE_EVENTS_FILE" 2>/dev/null
}

# Emit event using key/value pairs instead of key=value strings
# Usage: emit_event_kv "event.type" key1 val1 key2 val2 ...
emit_event_kv() {
  local event_type="$1"
  shift

  if (( $# % 2 != 0 )); then
    die 2 "emit_event_kv requires key/value pairs"
  fi

  local kvs=()
  while [[ $# -gt 0 ]]; do
    kvs+=("$1=$2")
    shift 2
  done

  emit_event "$event_type" "${kvs[@]+"${kvs[@]}"}"
}
