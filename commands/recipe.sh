#!/bin/bash
# broadside recipe - Manage saved workflows

# Source worktree helpers (used by recipe run --worktrees)
source "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)/lib/recipe_worktrees.sh"

cmd_recipe_usage() {
  cat <<EOF
${BOLD}broadside recipe${NC} - Manage saved workflows

${BOLD}USAGE${NC}
  broadside recipe <subcommand> [args]

${BOLD}SUBCOMMANDS${NC}
  create               Interactively create a new recipe
  save <name>          Save current session config as recipe
  run <name>           Run a saved recipe
  compose <a> <b>      Run recipes sequentially (optionally save)
  list                 List available recipes
  show <name>          Show recipe details
  delete <name>        Delete a recipe

${BOLD}EXAMPLES${NC}
  broadside recipe save readme-check     # Save current session
  broadside recipe list                  # List all recipes
  broadside recipe run readme-check      # Run saved recipe
  broadside recipe show readme-check     # Show recipe details
  broadside recipe run pr-issue-worktrees --items "pr:123,issue:456"
  broadside recipe compose readme-check dep-audit --name nightly

${BOLD}RECIPE FILE${NC}
  Recipes are stored in: ~/.config/broadside/recipes/
  Format: YAML for easy editing

${BOLD}TEMPLATE VARIABLES${NC}
  {{GIT_BRANCH}}       Current git branch in recipe directory
  {{DATE}}             Current date (YYYY-MM-DD)
  {{REPO_NAME}}        Repository name (git root basename)
  {{PANE_INDEX}}       Pane index (0-based, when broadcast with templates)
EOF
}

cmd_recipe() {
  ensure_config_dir

  if [[ $# -eq 0 ]]; then
    cmd_recipe_usage
    exit 0
  fi

  local subcmd=$1
  shift

  case $subcmd in
    create)
      recipe_create "$@"
      ;;
    save)
      recipe_save "$@"
      ;;
    run)
      recipe_run "$@"
      ;;
    compose)
      recipe_compose "$@"
      ;;
    list)
      recipe_list "$@"
      ;;
    show)
      recipe_show "$@"
      ;;
    delete)
      recipe_delete "$@"
      ;;
    -h|--help)
      cmd_recipe_usage
      exit 0
      ;;
    *)
      die 2 "Unknown recipe command: $subcmd. Run 'broadside recipe --help' for usage."
      ;;
  esac
}

recipe_create() {
  # Handle --help
  if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
    echo "Usage: broadside recipe create"
    echo ""
    echo "Interactively create a new recipe by answering prompts for:"
    echo "  - Recipe name"
    echo "  - Description"
    echo "  - Model (haiku/sonnet/opus)"
    echo "  - Directory to scan"
    echo "  - Pattern for subdirectories (optional)"
    echo "  - System prompt"
    exit 0
  fi

  echo -e "${BOLD}Create New Recipe${NC}"
  echo -e "${DIM}────────────────────────────────────────${NC}"
  echo ""

  # Name
  local name=""
  while [[ -z "$name" ]]; do
    read -rp "Recipe name (alphanumeric, dash, underscore): " name
    if [[ -z "$name" ]]; then
      echo -e "${RED}Name is required.${NC}"
      continue
    fi
    if [[ ! "$name" =~ ^[a-zA-Z0-9_-]+$ ]]; then
      echo -e "${RED}Invalid name. Use only alphanumeric, dash, underscore.${NC}"
      name=""
      continue
    fi
    if [[ -f "$RECIPES_DIR/${name}.yaml" ]]; then
      echo -e "${YELLOW}Recipe '$name' already exists.${NC}"
      read -rp "Overwrite? [y/N] " overwrite
      if [[ ! "$overwrite" =~ ^[Yy]$ ]]; then
        name=""
        continue
      fi
    fi
  done

  # Description
  local description=""
  read -rp "Description (optional): " description

  # Model
  local model=""
  while [[ -z "$model" ]]; do
    read -rp "Model [haiku/sonnet/opus] (default: haiku): " model
    model="${model:-haiku}"
    if ! is_valid_claude_model "$model"; then
      echo -e "${RED}Invalid model. Must be haiku, sonnet, or opus.${NC}"
      model=""
    fi
  done

  # Directory
  local directory=""
  read -rp "Directory to scan (default: .): " directory
  directory="${directory:-.}"

  # Pattern
  local pattern=""
  read -rp "Pattern for subdirectories (optional, e.g., 'app-*'): " pattern

  # Prompt
  echo ""
  echo -e "Enter the system prompt (end with a blank line):"
  local prompt=""
  local line=""
  while IFS= read -r line; do
    [[ -z "$line" ]] && break
    if [[ -z "$prompt" ]]; then
      prompt="$line"
    else
      prompt="$prompt"$'\n'"$line"
    fi
  done

  if [[ -z "$prompt" ]]; then
    echo -e "${YELLOW}No prompt entered. Recipe will have empty prompt.${NC}"
  fi

  # Write the recipe file
  local recipe_file="$RECIPES_DIR/${name}.yaml"

  # Escape values for safe YAML (single-quote wrapping, escape embedded single quotes)
  local yaml_desc="${description//\'/\'\'}"
  local yaml_pattern="${pattern//\'/\'\'}"
  local yaml_dir="${directory//\'/\'\'}"

  cat > "$recipe_file" <<EOF
# Broadside Recipe: $name
# Created: $(date -Iseconds)

name: $name
description: '${yaml_desc}'
model: $model
directory: '${yaml_dir}'
pattern: '${yaml_pattern}'
prompt: |
EOF

  # Append prompt lines with proper indentation
  if [[ -n "$prompt" ]]; then
    while IFS= read -r line; do
      echo "  $line" >> "$recipe_file"
    done <<< "$prompt"
  else
    echo "  " >> "$recipe_file"
  fi

  echo ""
  log_success "Created recipe: $name"
  echo ""
  echo -e "  ${DIM}File:${NC} $recipe_file"
  echo -e "  ${DIM}Run:${NC}  broadside recipe run $name"
  echo ""
}

recipe_save() {
  local name=""
  local prompt=""

  while [[ $# -gt 0 ]]; do
    case $1 in
      -h|--help)
        echo "Usage: broadside recipe save <name> [--prompt 'initial prompt']"
        exit 0
        ;;
      -p|--prompt)
        prompt="$2"
        shift 2
        ;;
      *)
        name="$1"
        shift
        ;;
    esac
  done

  if [[ -z "$name" ]]; then
    die 2 "Recipe name required. Usage: broadside recipe save <name>"
  fi

  # Validate name
  if [[ ! "$name" =~ ^[a-zA-Z0-9_-]+$ ]]; then
    die 2 "Invalid recipe name. Use only alphanumeric, dash, underscore."
  fi

  # Check for current session config
  local config_file="$CONFIG_DIR/current-session.json"
  if [[ ! -f "$config_file" ]]; then
    die 1 "No broadside session found. Run 'broadside launch' first."
  fi

  # Read current session config
  local model pattern directories
  model=$(jq -r '.model' "$config_file")
  directories=$(jq -r '.directories | join("\n")' "$config_file")

  # Determine pattern from directories
  # Get the common parent
  local first_dir
  first_dir=$(echo "$directories" | head -1)
  local parent_dir
  parent_dir=$(dirname "$first_dir")

  # Create recipe file
  local recipe_file="$RECIPES_DIR/${name}.yaml"

  cat > "$recipe_file" <<EOF
# Broadside Recipe: $name
# Created: $(date -Iseconds)

name: $name
description: ""
model: $model
directory: $parent_dir
pattern: ""
prompt: |
  $prompt
EOF

  log_success "Saved recipe: $name"
  echo ""
  echo -e "  ${DIM}File:${NC} $recipe_file"
  echo -e "  ${DIM}Run:${NC}  broadside recipe run $name"
  echo ""
  echo -e "  ${DIM}Edit the recipe to customize directory, pattern, and prompt${NC}"
}

recipe_run() {
  local name=""
  local yes=false
  local items_raw=""
  local worktree_dir_override=""
  local worktree_branch_prefix_override=""
  local worktree_base_override=""
  local worktrees_enabled=false
  local metrics=false
  local error_patterns_raw=""
  local attach=true

  while [[ $# -gt 0 ]]; do
    case $1 in
      -h|--help)
        echo "Usage: broadside recipe run <name> [--yes] [--metrics] [--items \"pr:123,issue:456\"] [--worktree-dir DIR] [--worktree-branch-prefix PREFIX] [--worktree-base REF]"
        exit 0
        ;;
      -y|--yes)
        yes=true
        shift
        ;;
      --items)
        [[ $# -ge 2 ]] || die 2 "Missing value for $1"
        items_raw="$2"
        shift 2
        ;;
      --worktree-dir)
        [[ $# -ge 2 ]] || die 2 "Missing value for $1"
        worktree_dir_override="$2"
        shift 2
        ;;
      --worktree-branch-prefix)
        [[ $# -ge 2 ]] || die 2 "Missing value for $1"
        worktree_branch_prefix_override="$2"
        shift 2
        ;;
      --worktree-base)
        [[ $# -ge 2 ]] || die 2 "Missing value for $1"
        worktree_base_override="$2"
        shift 2
        ;;
      --metrics)
        metrics=true
        shift
        ;;
      --no-attach)
        attach=false
        shift
        ;;
      --error-pattern)
        [[ $# -ge 2 ]] || die 2 "Missing value for $1"
        error_patterns_raw="${error_patterns_raw:+${error_patterns_raw}|}$2"
        shift 2
        ;;
      *)
        name="$1"
        shift
        ;;
    esac
  done

  if [[ -z "$name" ]]; then
    die 2 "Recipe name required. Usage: broadside recipe run <name>"
  fi

  local recipe_file="$RECIPES_DIR/${name}.yaml"
  if [[ ! -f "$recipe_file" ]]; then
    die 1 "Recipe not found: $name"
  fi

  # Parse YAML (simple grep-based for bash)
  local model directory pattern prompt
  local worktrees worktree_dir worktree_branch_prefix worktree_base
  local recipe_error_patterns
  model=$(recipe_get_value "model" "$recipe_file")
  directory=$(recipe_get_value "directory" "$recipe_file")
  pattern=$(recipe_get_value "pattern" "$recipe_file")
  worktrees=$(recipe_get_value "worktrees" "$recipe_file")
  worktree_dir=$(recipe_get_value "worktree_dir" "$recipe_file")
  worktree_branch_prefix=$(recipe_get_value "worktree_branch_prefix" "$recipe_file")
  worktree_base=$(recipe_get_value "worktree_base" "$recipe_file")
  recipe_error_patterns=$(recipe_get_list "error_patterns" "$recipe_file")

  # Extract multiline prompt (everything after "prompt: |" until next key or EOF)
  prompt=$(sed -n '/^prompt:/,/^[a-z]/p' "$recipe_file" | tail -n +2 | grep -v '^[a-z]' | sed 's/^  //' || true)
  local stages_raw
  stages_raw=$(recipe_get_stages "$recipe_file")

  # Default directory to current if empty
  directory="${directory:-.}"

  if [[ "$worktrees" == "true" ]]; then
    worktrees_enabled=true
    [[ -n "$items_raw" ]] || die 2 "Items required. Use --items \"pr:123,issue:456\"."
  fi

  # Expand recipe-level template variables
  if [[ -n "$stages_raw" ]]; then
    recipe_run_stages "$recipe_file" "$directory" "$pattern" "$model" "$metrics" "$attach" "$error_patterns_raw"
    return
  fi

  if [[ -n "$prompt" ]]; then
    prompt=$(expand_recipe_template "$prompt" "$directory")
  fi

  local metrics_start_ts=""
  if [[ "$metrics" == "true" ]]; then
    metrics_start_ts=$(date -u -Iseconds)
  fi

  # Show what we're about to do
  echo -e "${BOLD}Recipe:${NC} $name"
  echo -e "  ${DIM}Directory:${NC} $directory"
  echo -e "  ${DIM}Pattern:${NC}   ${pattern:-'(all subdirs)'}"
  echo -e "  ${DIM}Model:${NC}     $model"
  if [[ "$worktrees_enabled" == "true" ]]; then
    local worktree_root_display
    worktree_root_display="${worktree_dir_override:-$worktree_dir}"
    worktree_root_display="${worktree_root_display:-.broadside-worktrees}"
    echo -e "  ${DIM}Worktrees:${NC} enabled"
    echo -e "  ${DIM}Items:${NC}     $items_raw"
    echo -e "  ${DIM}WT Root:${NC}   $worktree_root_display"
  fi
  if [[ -n "$prompt" ]]; then
    echo -e "  ${DIM}Prompt:${NC}"
    echo "$prompt" | head -3 | sed 's/^/    /'
    [[ $(echo "$prompt" | wc -l) -gt 3 ]] && echo "    ..."
  fi
  echo ""

  # A preview executes nothing, so there is nothing to confirm.
  if [[ "$yes" != "true" ]] && [[ -t 0 ]] && ! is_dry_run; then
    read -rp "Run this recipe? [y/N] " confirm
    if [[ ! "$confirm" =~ ^[Yy]$ ]]; then
      log_info "Cancelled"
      exit 0
    fi
  fi

  # recipe_prepare_worktrees creates real git worktrees and branches, and the
  # panes a real run would use live inside them. A preview must create nothing,
  # so describe the worktrees instead of launching against directories that do
  # not exist yet.
  if [[ "$worktrees_enabled" == "true" ]] && is_dry_run; then
    local wt_root_preview
    wt_root_preview="${worktree_dir_override:-$worktree_dir}"
    wt_root_preview="${wt_root_preview:-.broadside-worktrees}"
    local item_count
    item_count=$(printf '%s' "$items_raw" | tr ',' '\n' | grep -c '[^[:space:]]' || true)
    log_dry_run "Would create $item_count git worktree(s) under '$wt_root_preview' for: $items_raw"
    log_dry_run "Would launch one pane per worktree (model: ${model:-default})"
    if [[ -n "$prompt" ]]; then
      log_dry_run "Would broadcast the recipe prompt, prefixed with the worktree instructions"
    fi
    if [[ "$attach" == "true" ]]; then
      log_dry_run "Would attach to the session"
    fi
    echo ""
    log_warn "Preview only - nothing was executed. Re-run without --dry-run to run this recipe."
    return 0
  fi

  if [[ "$worktrees_enabled" == "true" ]]; then
    local run_dir
    run_dir=$(recipe_prepare_worktrees \
      "$items_raw" \
      "${worktree_dir_override:-$worktree_dir}" \
      "${worktree_branch_prefix_override:-$worktree_branch_prefix}" \
      "${worktree_base_override:-$worktree_base}")
    directory="$run_dir"
    pattern="*"
    prompt=$(recipe_prepend_worktree_prompt "$prompt")
    if [[ -n "$prompt" ]]; then
      prompt=$(expand_recipe_template "$prompt" "$directory")
    fi
  fi

  if [[ -n "$recipe_error_patterns" ]]; then
    local joined=""
    local pattern_line
    while IFS= read -r pattern_line; do
      [[ -z "$pattern_line" ]] && continue
      if [[ -z "$joined" ]]; then
        joined="$pattern_line"
      else
        joined="$joined|$pattern_line"
      fi
    done <<< "$recipe_error_patterns"
    error_patterns_raw="${error_patterns_raw:+${error_patterns_raw}|}$joined"
  fi

  local broadcast_template=false
  if [[ "$prompt" == *"{{"* && "$prompt" == *"}}"* ]]; then
    broadcast_template=true
  fi

  # Build launch command
  local launch_args=()
  launch_args+=("$directory")
  if [[ -n "$model" ]]; then
    launch_args+=("--model" "$model")
  fi
  [[ -n "$pattern" ]] && launch_args+=("--pattern" "$pattern")
  launch_args+=("--no-attach")

  # Launch
  log_info "Launching broadside session..."

  # Source and run launch command
  local script_dir
  script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)"
  source "$script_dir/commands/launch.sh"
  cmd_launch "${launch_args[@]+"${launch_args[@]}"}"

  # cmd_launch previewed the panes and created no session, so every step below
  # would either die with "no session" or act on a session somebody else owns.
  # Preview the rest of the recipe and stop.
  if is_dry_run; then
    if [[ -n "$prompt" ]]; then
      log_dry_run "Would broadcast to every pane in the session launch would create:"
      local prompt_line
      while IFS= read -r prompt_line; do
        log_dry_run "    $prompt_line"
      done <<< "$(printf '%s\n' "$prompt" | head -5)"
      [[ $(printf '%s\n' "$prompt" | wc -l | tr -d ' ') -gt 5 ]] && log_dry_run "    ..."
    fi
    if [[ "$metrics" == "true" ]]; then
      log_dry_run "Would wait for panes to go idle, capture output, and record metrics for '$name'"
    fi
    if [[ "$attach" == "true" ]]; then
      log_dry_run "Would attach to the session"
    fi
    echo ""
    log_warn "Preview only - nothing was executed. Re-run without --dry-run to run this recipe."
    return 0
  fi

  if [[ "$worktrees_enabled" == "true" ]]; then
    recipe_warn_missing_worktree_panes "$directory"
  fi

  # If prompt specified, broadcast it
  if [[ -n "$prompt" ]]; then
    log_info "Broadcasting prompt..."
    sleep 2  # Give panes time to initialize
    source "$script_dir/commands/broadcast.sh"
    if [[ "$broadcast_template" == "true" ]]; then
      echo "$prompt" | cmd_broadcast --yes --template
    else
      echo "$prompt" | cmd_broadcast --yes
    fi
  fi

  if [[ "$metrics" == "true" ]]; then
    source "$script_dir/commands/wait.sh"
    if [[ -n "$error_patterns_raw" ]]; then
      BROADSIDE_ERROR_PATTERNS="$error_patterns_raw" cmd_wait
    else
      cmd_wait
    fi
    source "$script_dir/commands/capture.sh"
    cmd_capture --json >/dev/null 2>&1 || true

    local metrics_end_ts
    metrics_end_ts=$(date -u -Iseconds)
    local start_epoch end_epoch duration
    start_epoch=$(date -j -f "%Y-%m-%dT%H:%M:%SZ" "$metrics_start_ts" +%s 2>/dev/null || date -d "$metrics_start_ts" +%s 2>/dev/null || echo 0)
    end_epoch=$(date -j -f "%Y-%m-%dT%H:%M:%SZ" "$metrics_end_ts" +%s 2>/dev/null || date -d "$metrics_end_ts" +%s 2>/dev/null || echo 0)
    if [[ "$start_epoch" -gt 0 && "$end_epoch" -gt 0 ]]; then
      duration=$((end_epoch - start_epoch))
    else
      duration=0
    fi
    local failures
    failures=$(metrics_get_last_capture_failure)
    local success="true"
    if [[ "$failures" -gt 0 ]]; then
      success="false"
    fi
    metrics_record_recipe_run "$name" "$metrics_start_ts" "$metrics_end_ts" "$duration" "$success"
  fi

  if [[ "$attach" == "true" ]]; then
    # Attach to session. get_broadside_session returns non-zero when nothing is
    # running; a bare substitution would end the run under `set -e` with no
    # message at all.
    local session=""
    if ! session=$(get_broadside_session) || [[ -z "$session" ]]; then
      die 4 "No broadside session to attach to."
    fi
    log_info "Attaching to session..."
    tmux_attach_or_switch "$session"
  fi
}

recipe_get_value() {
  local key=$1
  local file=$2
  local raw
  raw=$(grep -m 1 "^${key}:" "$file" 2>/dev/null | sed "s/^${key}: *//" || true)
  # Strip surrounding quotes (single or double) and unescape YAML single-quote pairs
  raw="${raw#\"}" ; raw="${raw%\"}"
  raw="${raw#\'}" ; raw="${raw%\'}"
  raw="${raw//\'\'/\'}"
  echo "$raw"
}

recipe_get_list() {
  local key=$1
  local file=$2

  local lines
  lines=$(sed -n "/^${key}:/,/^[a-z]/p" "$file" | tail -n +2 | grep -v '^[a-z]' | sed 's/^  - //')
  echo "$lines"
}

recipe_get_stages() {
  local file=$1
  awk '
    BEGIN { in_stages=0; name=""; filter="all"; prompt=""; in_prompt=0; }
    /^[[:space:]]*stages:/ { in_stages=1; next }
    in_stages && /^[^[:space:]]/ {
      if (name != "") {
        gsub(/\n$/, "", prompt)
        gsub(/\\/,"\\\\", prompt)
        gsub(/\t/,"  ", prompt)
        gsub(/\n/,"\\n", prompt)
        print name "\t" filter "\t" prompt
      }
      exit
    }
    in_stages {
      if ($0 ~ /^[[:space:]]*-[[:space:]]+name:[[:space:]]*/) {
        if (name != "") {
          gsub(/\n$/, "", prompt)
          gsub(/\\/,"\\\\", prompt)
          gsub(/\t/,"  ", prompt)
          gsub(/\n/,"\\n", prompt)
          print name "\t" filter "\t" prompt
        }
        name=$0
        sub(/^[[:space:]]*-[[:space:]]+name:[[:space:]]*/, "", name)
        filter="all"
        prompt=""
        in_prompt=0
        next
      }
      if ($0 ~ /^[[:space:]]*filter:[[:space:]]*/) {
        filter=$0
        sub(/^[[:space:]]*filter:[[:space:]]*/, "", filter)
        next
      }
      if (index($0, "prompt: |") > 0) {
        in_prompt=1
        next
      }
      if (in_prompt) {
        if ($0 ~ /^[[:space:]]{6}/) {
          line=$0
          sub(/^[[:space:]]{6}/, "", line)
          prompt=prompt line "\n"
          next
        }
        if ($0 ~ /^[[:space:]]{4}[a-zA-Z]/) {
          in_prompt=0
        }
      }
    }
    END {
      if (name != "") {
        gsub(/\n$/, "", prompt)
        gsub(/\\/,"\\\\", prompt)
        gsub(/\t/,"  ", prompt)
        gsub(/\n/,"\\n", prompt)
        print name "\t" filter "\t" prompt
      }
    }
  ' "$file"
}

recipe_run_stages() {
  local recipe_file=$1
  local base_dir=$2
  local base_pattern=$3
  local base_model=$4
  local metrics=$5
  local attach=$6
  local error_patterns_raw=$7

  local stages_raw
  stages_raw=$(recipe_get_stages "$recipe_file")
  [[ -n "$stages_raw" ]] || die 2 "No stages found in recipe."

  local stage_names=()
  local stage_filters=()
  local stage_prompts=()

  while IFS=$'\t' read -r name filter prompt_escaped; do
    local prompt
    prompt=$(printf '%b' "${prompt_escaped//\\n/\\n}")
    stage_names+=("$name")
    stage_filters+=("${filter:-all}")
    stage_prompts+=("$prompt")
  done <<< "$stages_raw"

  local stage_count=${#stage_names[@]}
  [[ $stage_count -gt 0 ]] || die 2 "No stages parsed."

  local launch_args=()
  launch_args+=("${base_dir:-.}")
  [[ -n "$base_model" ]] && launch_args+=("--model" "$base_model")
  [[ -n "$base_pattern" ]] && launch_args+=("--pattern" "$base_pattern")
  launch_args+=("--no-attach")

  local script_dir
  script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)"
  source "$script_dir/commands/launch.sh"
  cmd_launch "${launch_args[@]+"${launch_args[@]}"}"

  # A dry run created no session, so preview the stage chain instead of
  # broadcasting into (or waiting on) whatever session happens to exist.
  if is_dry_run; then
    local pidx
    for ((pidx = 0; pidx < stage_count; pidx++)); do
      log_dry_run "Stage $((pidx + 1))/$stage_count: ${stage_names[$pidx]} (panes: ${stage_filters[$pidx]})"
      local preview_prompt="${stage_prompts[$pidx]}"
      if [[ -n "$preview_prompt" ]]; then
        preview_prompt=$(expand_recipe_template "$preview_prompt" "${base_dir:-.}")
        local preview_line
        while IFS= read -r preview_line; do
          log_dry_run "    $preview_line"
        done <<< "$(printf '%s\n' "$preview_prompt" | head -3)"
      fi
      log_dry_run "  Would wait for idle, then capture pane output for the next stage"
    done
    if [[ "$attach" == "true" ]]; then
      log_dry_run "Would attach to the session"
    fi
    echo ""
    log_warn "Preview only - nothing was executed. Re-run without --dry-run to run this recipe."
    return 0
  fi

  # get_broadside_session returns non-zero when no session exists; under `set -e`
  # a bare substitution would abort the recipe with no message.
  local session=""
  if ! session=$(get_broadside_session) || [[ -z "$session" ]]; then
    die 4 "No broadside session found after launch."
  fi
  pipeline_status_init "$session" "$stage_count"

  local prev_output=""
  local prev_results=""

  local idx
  for ((idx = 0; idx < stage_count; idx++)); do
    local stage_name="${stage_names[$idx]}"
    local stage_filter="${stage_filters[$idx]}"
    local stage_prompt="${stage_prompts[$idx]}"

    pipeline_status_stage_start "$session" "$((idx + 1))" "$stage_name" "$stage_count"

    if [[ -n "$stage_prompt" ]]; then
      stage_prompt=$(expand_recipe_template "$stage_prompt" "${base_dir:-.}")
      stage_prompt=$(expand_pipeline_template "$stage_prompt" "$prev_output")
    fi

    local panes_arg=""
    if [[ -n "$prev_results" && "$stage_filter" != "all" ]]; then
      local selected
      if [[ "$stage_filter" == "failures" ]]; then
        selected=$(echo "$prev_results" | awk '$2=="failure"{print $1}' | paste -sd, -)
      elif [[ "$stage_filter" == "success" ]]; then
        selected=$(echo "$prev_results" | awk '$2=="success"{print $1}' | paste -sd, -)
      else
        selected=""
      fi
      if [[ -z "$selected" ]]; then
        pipeline_status_stage_end "$session" "$((idx + 1))" "$stage_name" "skipped"
        die 1 "No panes matched filter '$stage_filter' for stage '$stage_name'."
      fi
      panes_arg="$selected"
    fi

    if [[ -n "$stage_prompt" ]]; then
      if ! declare -f cmd_broadcast >/dev/null 2>&1; then
        source "$script_dir/commands/broadcast.sh"
      fi
      if [[ -n "$panes_arg" ]]; then
        echo "$stage_prompt" | cmd_broadcast --yes --template --panes "$panes_arg"
      else
        echo "$stage_prompt" | cmd_broadcast --yes --template
      fi
    fi

    if ! declare -f cmd_wait >/dev/null 2>&1; then
      source "$script_dir/commands/wait.sh"
    fi
    if [[ -n "$error_patterns_raw" ]]; then
      BROADSIDE_ERROR_PATTERNS="$error_patterns_raw" cmd_wait
    else
      cmd_wait
    fi

    if ! declare -f cmd_capture >/dev/null 2>&1; then
      source "$script_dir/commands/capture.sh"
    fi
    local capture_json
    capture_json=$(cmd_capture --json 2>/dev/null || echo "[]")

    prev_output=$(echo "$capture_json" | jq -r '.[] | "## " + .dir + "\n" + .output + "\n"' 2>/dev/null || echo "")

    local pane_map=()
    while IFS= read -r pane_line; do
      [[ -n "$pane_line" ]] && pane_map+=("$pane_line")
    done < <(tmux list-panes -t "$session" -F '#{pane_id}|#{pane_current_path}')

    prev_results=""
    while IFS=$'\t' read -r dir output; do
      local status
      status=$(metrics_classify_output "$output")
      local index=1
      local line
      for line in "${pane_map[@]+"${pane_map[@]}"}"; do
        local pane_dir="${line#*|}"
        if [[ "$pane_dir" == "$dir" ]]; then
          prev_results="${prev_results}${index} ${status}\n"
          break
        fi
        index=$((index + 1))
      done
    done < <(echo "$capture_json" | jq -r '.[] | "\(.dir)\t\(.output)"')

    pipeline_status_stage_end "$session" "$((idx + 1))" "$stage_name" "completed"
  done

  if [[ "$metrics" == "true" ]]; then
    if ! declare -f cmd_capture >/dev/null 2>&1; then
      source "$script_dir/commands/capture.sh"
    fi
    cmd_capture --json >/dev/null 2>&1 || true
  fi

  if [[ "$attach" == "true" ]]; then
    log_info "Attaching to session..."
    tmux_attach_or_switch "$session"
  fi
}

recipe_compose() {
  local yes=false
  local save_name=""
  local new_session=false
  local on_error="abort"
  local stages=()

  while [[ $# -gt 0 ]]; do
    case $1 in
      -y|--yes)
        yes=true
        shift
        ;;
      --name)
        [[ $# -ge 2 ]] || die 2 "Missing value for $1"
        save_name="$2"
        shift 2
        ;;
      --new-session)
        new_session=true
        shift
        ;;
      --on-error)
        [[ $# -ge 2 ]] || die 2 "Missing value for $1"
        on_error="$2"
        shift 2
        ;;
      -h|--help)
        echo "Usage: broadside recipe compose <a> <b> ... [--name composed] [--new-session] [--on-error abort|continue]"
        exit 0
        ;;
      *)
        stages+=("$1")
        shift
        ;;
    esac
  done

  if [[ ${#stages[@]} -lt 2 ]]; then
    die 2 "Provide at least two recipe names to compose."
  fi

  if [[ "$on_error" != "abort" && "$on_error" != "continue" ]]; then
    die 2 "Invalid --on-error value: $on_error (use abort|continue)."
  fi

  local stage
  for stage in "${stages[@]+"${stages[@]}"}"; do
    [[ -f "$RECIPES_DIR/${stage}.yaml" ]] || die 1 "Recipe not found: $stage"
  done

  if [[ -n "$save_name" ]]; then
    local out_file="$RECIPES_DIR/${save_name}.yaml"
    cat > "$out_file" <<EOF
name: $save_name
description: ""
stages:
EOF
    for stage in "${stages[@]+"${stages[@]}"}"; do
      echo "  - $stage" >> "$out_file"
    done
    echo "on_error: $on_error" >> "$out_file"
    echo "new_session: $new_session" >> "$out_file"
    log_success "Saved composed recipe: $save_name"
  fi

  local first_recipe="${stages[0]}"
  local first_file="$RECIPES_DIR/${first_recipe}.yaml"
  local base_dir
  base_dir=$(recipe_get_value "directory" "$first_file")
  local base_pattern
  base_pattern=$(recipe_get_value "pattern" "$first_file")
  local base_model
  base_model=$(recipe_get_value "model" "$first_file")

  if [[ "$yes" != "true" ]] && [[ -t 0 ]]; then
    read -rp "Run composed recipes? [y/N] " confirm
    if [[ ! "$confirm" =~ ^[Yy]$ ]]; then
      log_info "Cancelled"
      exit 0
    fi
  fi

  local idx=0
  for stage in "${stages[@]+"${stages[@]}"}"; do
    idx=$((idx + 1))
    if [[ "$new_session" == "true" || $idx -eq 1 ]]; then
      recipe_run --yes --no-attach "$stage"
    else
      local stage_file="$RECIPES_DIR/${stage}.yaml"
      local stage_dir stage_pattern stage_model stage_prompt
      stage_dir=$(recipe_get_value "directory" "$stage_file")
      stage_pattern=$(recipe_get_value "pattern" "$stage_file")
      stage_model=$(recipe_get_value "model" "$stage_file")
      stage_prompt=$(sed -n '/^prompt:/,/^[a-z]/p' "$stage_file" | tail -n +2 | grep -v '^[a-z]' | sed 's/^  //')

      if [[ "${stage_dir:-.}" != "${base_dir:-.}" || "${stage_pattern:-}" != "${base_pattern:-}" || "${stage_model:-}" != "${base_model:-}" ]]; then
        die 2 "Stage '$stage' differs from first recipe. Use --new-session for mixed stages."
      fi

      if [[ -n "$stage_prompt" ]]; then
        stage_prompt=$(expand_recipe_template "$stage_prompt" "${base_dir:-.}")
        source "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)/commands/broadcast.sh"
        echo "$stage_prompt" | cmd_broadcast --yes --template
      fi

      source "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)/commands/wait.sh"
      if ! cmd_wait; then
        if [[ "$on_error" == "abort" ]]; then
          die 1 "Stage '$stage' failed during wait."
        fi
      fi
    fi
  done

  local session
  session=$(get_broadside_session)
  log_info "Attaching to session..."
  tmux_attach_or_switch "$session"
}


recipe_list() {
  echo -e "${BOLD}Saved Recipes${NC}"
  echo ""

  if [[ ! -d "$RECIPES_DIR" ]] || [[ -z "$(ls -A "$RECIPES_DIR" 2>/dev/null)" ]]; then
    echo -e "  ${DIM}No recipes saved yet.${NC}"
    echo ""
    echo -e "  Create one with: ${BOLD}broadside recipe save <name>${NC}"
    return
  fi

  for recipe in "$RECIPES_DIR"/*.yaml; do
    [[ -f "$recipe" ]] || continue
    local name
    name=$(basename "$recipe" .yaml)
    local desc
    desc=$(grep '^description:' "$recipe" | sed 's/description: *//' | sed 's/"//g')
    local model
    model=$(grep '^model:' "$recipe" | sed 's/model: *//')

    printf "  ${CYAN}%-20s${NC} ${DIM}(%s)${NC}" "$name" "$model"
    [[ -n "$desc" ]] && printf "  %s" "$desc"
    echo ""
  done
  echo ""
}

recipe_show() {
  local name=$1

  if [[ -z "$name" ]]; then
    die 2 "Recipe name required. Usage: broadside recipe show <name>"
  fi

  local recipe_file="$RECIPES_DIR/${name}.yaml"
  if [[ ! -f "$recipe_file" ]]; then
    die 1 "Recipe not found: $name"
  fi

  echo -e "${BOLD}Recipe: $name${NC}"
  echo -e "${DIM}────────────────────────────────────────${NC}"
  cat "$recipe_file"
}

recipe_delete() {
  local name=$1

  if [[ -z "$name" ]]; then
    die 2 "Recipe name required. Usage: broadside recipe delete <name>"
  fi

  local recipe_file="$RECIPES_DIR/${name}.yaml"
  if [[ ! -f "$recipe_file" ]]; then
    die 1 "Recipe not found: $name"
  fi

  rm "$recipe_file"
  log_success "Deleted recipe: $name"
}
