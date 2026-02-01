#!/bin/bash
# Structured event logging

# Rotate events file if > 10MB
_rotate_events_file() {
  [[ -f "$WIZARD_EVENTS_FILE" ]] || return 0
  local size
  size=$(wc -c < "$WIZARD_EVENTS_FILE" 2>/dev/null | tr -d ' ')
  if [[ "$size" -gt 10485760 ]]; then
    [[ -f "${WIZARD_EVENTS_FILE}.2" ]] && mv "${WIZARD_EVENTS_FILE}.2" "${WIZARD_EVENTS_FILE}.3"
    [[ -f "${WIZARD_EVENTS_FILE}.1" ]] && mv "${WIZARD_EVENTS_FILE}.1" "${WIZARD_EVENTS_FILE}.2"
    mv "$WIZARD_EVENTS_FILE" "${WIZARD_EVENTS_FILE}.1"
  fi
}

# Emit a structured JSON event to the events log
# Usage: emit_event "event.type" key1=val1 key2=val2 ...
emit_event() {
  [[ "$WIZARD_EVENTS_ENABLED" == "true" ]] || return 0

  local event_type="$1"
  shift

  ensure_config_dir
  _rotate_events_file

  local timestamp
  timestamp=$(date -Iseconds 2>/dev/null || date +%Y-%m-%dT%H:%M:%S%z)

  local session
  session=$(get_wizard_session 2>/dev/null || echo "")

  if command -v jq &>/dev/null; then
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
    jq -n -c "${jq_args[@]}" \
      "{timestamp:\$ts,type:\$type,session:\$session,data:${data_expr}}" \
      >> "$WIZARD_EVENTS_FILE" 2>/dev/null
  else
    local data="{"
    local first=true
    for kv in "$@"; do
      local key="${kv%%=*}"
      local val="${kv#*=}"
      local escaped_val
      escaped_val=$(json_escape_string "$val")
      if [[ "$first" == "true" ]]; then
        first=false
      else
        data+=","
      fi
      data+="\"${key}\":\"${escaped_val}\""
    done
    data+="}"
    local escaped_session
    escaped_session=$(json_escape_string "${session:-none}")
    printf '{"timestamp":"%s","type":"%s","session":"%s","data":%s}\n' \
      "$timestamp" "$event_type" "$escaped_session" "$data" \
      >> "$WIZARD_EVENTS_FILE" 2>/dev/null
  fi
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

  emit_event "$event_type" "${kvs[@]}"
}
