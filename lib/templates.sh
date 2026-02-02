#!/bin/bash
# Template expansion utilities

# Template expansion for per-pane variable interpolation
# Usage: expand_template "template string" pane_id pane_index
# Replaces: {{dir}}, {{basename}}, {{branch}}, {{index}}, {{PANE_INDEX}}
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
  result="${result//\{\{PANE_INDEX\}\}/${pane_index}}"

  printf '%s' "$result"
}

# Template expansion for recipe prompts
# Usage: expand_recipe_template "template string" base_dir
# Replaces: {{GIT_BRANCH}}, {{DATE}}, {{REPO_NAME}}
expand_recipe_template() {
  local template="$1"
  local base_dir="$2"

  local branch=""
  local repo_root=""
  local repo_name=""
  if [[ -n "$base_dir" ]]; then
    branch=$(git -C "$base_dir" branch --show-current 2>/dev/null || echo "")
    repo_root=$(git -C "$base_dir" rev-parse --show-toplevel 2>/dev/null || echo "")
    if [[ -n "$repo_root" ]]; then
      repo_name=$(basename "$repo_root" 2>/dev/null || echo "")
    fi
  fi
  local date_str
  date_str=$(date +%Y-%m-%d)

  local result="$template"
  result="${result//\{\{GIT_BRANCH\}\}/${branch}}"
  result="${result//\{\{DATE\}\}/${date_str}}"
  result="${result//\{\{REPO_NAME\}\}/${repo_name}}"

  printf '%s' "$result"
}

# Template expansion for pipeline stages
# Usage: expand_pipeline_template "template string" prev_output
# Replaces: {{PREV_OUTPUT}}
expand_pipeline_template() {
  local template="$1"
  local prev_output="$2"

  local result="$template"
  result="${result//\{\{PREV_OUTPUT\}\}/${prev_output}}"

  printf '%s' "$result"
}

# Send prompt to a single pane (used by template/filter/dispatch modes)
send_to_pane() {
  local pane_id="$1"
  local prompt="$2"
  tmux send-keys -t "$pane_id" "$prompt" Enter
}
