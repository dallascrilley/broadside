#!/bin/bash
# Escalation helpers

escalations_init() {
  ensure_config_dir
  mkdir -p "$ESCALATIONS_DIR"
}

escalations_write() {
  local session=$1
  local pane_id=$2
  local pane_path=$3
  local pattern=$4
  local context=$5

  escalations_init

  local timestamp
  timestamp=$(date -u +"%Y%m%dT%H%M%SZ")
  local pane_label
  pane_label="${pane_id#%}"
  local file="$ESCALATIONS_DIR/${timestamp}-${session}-pane${pane_label}.md"

  cat > "$file" <<EOF
# Broadside Escalation

- Session: $session
- Pane: $pane_id
- Directory: $pane_path
- Timestamp: $(date -u -Iseconds)
- Pattern: $pattern

## Context

\`\`\`
$context
\`\`\`
EOF

  printf '%s' "$file"
}

escalations_list() {
  local limit=${1:-10}
  escalations_init

  local files=()
  while IFS= read -r f; do
    [[ -n "$f" ]] && files+=("$f")
  done < <(ls -t "$ESCALATIONS_DIR"/*.md 2>/dev/null || true)

  if [[ ${#files[@]} -eq 0 ]]; then
    echo "No escalations found."
    return 0
  fi

  local count=0
  local file
  for file in "${files[@]+"${files[@]}"}"; do
    count=$((count + 1))
    [[ $count -le $limit ]] || break
    local title
    title=$(grep -m 1 "^# " "$file" | sed 's/^# //')
    local meta
    meta=$(grep -m 1 "^- Timestamp:" "$file" | sed 's/^- Timestamp: //')
    local pane
    pane=$(grep -m 1 "^- Pane:" "$file" | sed 's/^- Pane: //')
    local dir
    dir=$(grep -m 1 "^- Directory:" "$file" | sed 's/^- Directory: //')
    printf "%s | %s | %s | %s\n" "$meta" "$pane" "$dir" "$title"
  done
}

escalations_show() {
  local file=$1
  escalations_init
  if [[ ! -f "$file" ]]; then
    local candidate="$ESCALATIONS_DIR/$file"
    [[ -f "$candidate" ]] || die 1 "Escalation not found: $file"
    file="$candidate"
  fi
  cat "$file"
}

escalations_notify() {
  local title=$1
  local message=$2

  if command -v terminal-notifier >/dev/null 2>&1; then
    terminal-notifier -title "$title" -message "$message" >/dev/null 2>&1 || true
    return 0
  fi
  if command -v notify-send >/dev/null 2>&1; then
    notify-send "$title" "$message" >/dev/null 2>&1 || true
    return 0
  fi
  return 1
}
