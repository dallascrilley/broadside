#!/bin/bash
# Template expansion utilities

# Template expansion for per-pane variable interpolation
# Usage: expand_template "template string" pane_id pane_index
# Replaces: {{dir}}, {{basename}}, {{branch}}, {{index}}
expand_template() {
  local template="$1"
  local pane_id="$2"
  local pane_index="$3"

  # Get pane working directory
  local pane_dir
  pane_dir=$(tmux display-message -t "$pane_id" -p '#{pane_current_path}' 2>/dev/null || echo "")

  local pane_basename
  pane_basename=$(basename "$pane_dir" 2>/dev/null || echo "")

  # Get git branch in pane directory
  local pane_branch
  pane_branch=$(git -C "$pane_dir" branch --show-current 2>/dev/null || echo "")

  # Replace template variables using bash native substitution (safe, no eval)
  local result="$template"
  result="${result//\{\{dir\}\}/${pane_dir}}"
  result="${result//\{\{basename\}\}/${pane_basename}}"
  result="${result//\{\{branch\}\}/${pane_branch}}"
  result="${result//\{\{index\}\}/${pane_index}}"

  printf '%s' "$result"
}

# Send prompt to a single pane (used by template/filter/dispatch modes)
send_to_pane() {
  local pane_id="$1"
  local prompt="$2"
  tmux send-keys -t "$pane_id" "$prompt" Enter
}
