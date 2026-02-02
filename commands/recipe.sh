#!/bin/bash
# wizard recipe - Manage saved workflows

cmd_recipe_usage() {
  cat <<EOF
${BOLD}wizard recipe${NC} - Manage saved workflows

${BOLD}USAGE${NC}
  wizard recipe <subcommand> [args]

${BOLD}SUBCOMMANDS${NC}
  create               Interactively create a new recipe
  save <name>          Save current session config as recipe
  run <name>           Run a saved recipe
  list                 List available recipes
  show <name>          Show recipe details
  delete <name>        Delete a recipe

${BOLD}EXAMPLES${NC}
  wizard recipe save readme-check     # Save current session
  wizard recipe list                  # List all recipes
  wizard recipe run readme-check      # Run saved recipe
  wizard recipe show readme-check     # Show recipe details
  wizard recipe run pr-issue-worktrees --items "pr:123,issue:456"

${BOLD}RECIPE FILE${NC}
  Recipes are stored in: ~/.config/tmux-wizard/recipes/
  Format: YAML for easy editing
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
      die 2 "Unknown recipe command: $subcmd. Run 'wizard recipe --help' for usage."
      ;;
  esac
}

recipe_create() {
  # Handle --help
  if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
    echo "Usage: wizard recipe create"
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
# Wizard Recipe: $name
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
  echo -e "  ${DIM}Run:${NC}  wizard recipe run $name"
  echo ""
}

recipe_save() {
  local name=""
  local prompt=""

  while [[ $# -gt 0 ]]; do
    case $1 in
      -h|--help)
        echo "Usage: wizard recipe save <name> [--prompt 'initial prompt']"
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
    die 2 "Recipe name required. Usage: wizard recipe save <name>"
  fi

  # Validate name
  if [[ ! "$name" =~ ^[a-zA-Z0-9_-]+$ ]]; then
    die 2 "Invalid recipe name. Use only alphanumeric, dash, underscore."
  fi

  # Check for current session config
  local config_file="$CONFIG_DIR/current-session.json"
  if [[ ! -f "$config_file" ]]; then
    die 1 "No wizard session found. Run 'wizard launch' first."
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
# Wizard Recipe: $name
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
  echo -e "  ${DIM}Run:${NC}  wizard recipe run $name"
  echo ""
  echo -e "  ${DIM}Edit the recipe to customize directory, pattern, and prompt${NC}"
}

recipe_run() {
  local name=""
  local yes=false
  local items=""
  local worktree_dir_override=""
  local worktree_branch_prefix_override=""
  local worktree_base_override=""
  local worktrees_enabled=false

  while [[ $# -gt 0 ]]; do
    case $1 in
      -h|--help)
        echo "Usage: wizard recipe run <name> [--yes] [--items \"pr:123,issue:456\"] [--worktree-dir DIR] [--worktree-branch-prefix PREFIX] [--worktree-base REF]"
        exit 0
        ;;
      -y|--yes)
        yes=true
        shift
        ;;
      --items)
        [[ $# -ge 2 ]] || die 2 "Missing value for $1"
        items="$2"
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
      *)
        name="$1"
        shift
        ;;
    esac
  done

  if [[ -z "$name" ]]; then
    die 2 "Recipe name required. Usage: wizard recipe run <name>"
  fi

  local recipe_file="$RECIPES_DIR/${name}.yaml"
  if [[ ! -f "$recipe_file" ]]; then
    die 1 "Recipe not found: $name"
  fi

  # Parse YAML (simple grep-based for bash)
  local model directory pattern prompt
  local worktrees worktree_dir worktree_branch_prefix worktree_base
  model=$(recipe_get_value "model" "$recipe_file")
  directory=$(recipe_get_value "directory" "$recipe_file")
  pattern=$(recipe_get_value "pattern" "$recipe_file")
  worktrees=$(recipe_get_value "worktrees" "$recipe_file")
  worktree_dir=$(recipe_get_value "worktree_dir" "$recipe_file")
  worktree_branch_prefix=$(recipe_get_value "worktree_branch_prefix" "$recipe_file")
  worktree_base=$(recipe_get_value "worktree_base" "$recipe_file")

  # Extract multiline prompt (everything after "prompt: |" until next key or EOF)
  prompt=$(sed -n '/^prompt:/,/^[a-z]/p' "$recipe_file" | tail -n +2 | grep -v '^[a-z]' | sed 's/^  //')

  # Default directory to current if empty
  directory="${directory:-.}"

  if [[ "$worktrees" == "true" ]]; then
    worktrees_enabled=true
    [[ -n "$items" ]] || die 2 "Items required. Use --items \"pr:123,issue:456\"."
  fi

  # Show what we're about to do
  echo -e "${BOLD}Recipe:${NC} $name"
  echo -e "  ${DIM}Directory:${NC} $directory"
  echo -e "  ${DIM}Pattern:${NC}   ${pattern:-'(all subdirs)'}"
  echo -e "  ${DIM}Model:${NC}     $model"
  if [[ "$worktrees_enabled" == "true" ]]; then
    local worktree_root_display
    worktree_root_display="${worktree_dir_override:-$worktree_dir}"
    worktree_root_display="${worktree_root_display:-.wizard-worktrees}"
    echo -e "  ${DIM}Worktrees:${NC} enabled"
    echo -e "  ${DIM}Items:${NC}     $items"
    echo -e "  ${DIM}WT Root:${NC}   $worktree_root_display"
  fi
  if [[ -n "$prompt" ]]; then
    echo -e "  ${DIM}Prompt:${NC}"
    echo "$prompt" | head -3 | sed 's/^/    /'
    [[ $(echo "$prompt" | wc -l) -gt 3 ]] && echo "    ..."
  fi
  echo ""

  if [[ "$yes" != "true" ]] && [[ -t 0 ]]; then
    read -rp "Run this recipe? [y/N] " confirm
    if [[ ! "$confirm" =~ ^[Yy]$ ]]; then
      log_info "Cancelled"
      exit 0
    fi
  fi

  if [[ "$worktrees_enabled" == "true" ]]; then
    local run_dir
    run_dir=$(recipe_prepare_worktrees \
      "$items" \
      "${worktree_dir_override:-$worktree_dir}" \
      "${worktree_branch_prefix_override:-$worktree_branch_prefix}" \
      "${worktree_base_override:-$worktree_base}")
    directory="$run_dir"
    pattern="*"
    prompt=$(recipe_prepend_worktree_prompt "$prompt")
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
  log_info "Launching wizard session..."

  # Source and run launch command
  local script_dir
  script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)"
  source "$script_dir/commands/launch.sh"
  cmd_launch "${launch_args[@]}"

  if [[ "$worktrees_enabled" == "true" ]]; then
    recipe_warn_missing_worktree_panes "$directory"
  fi

  # If prompt specified, broadcast it
  if [[ -n "$prompt" ]]; then
    log_info "Broadcasting prompt..."
    sleep 2  # Give panes time to initialize
    source "$script_dir/commands/broadcast.sh"
    echo "$prompt" | cmd_broadcast --yes
  fi

  # Attach to session
  local session
  session=$(get_wizard_session)
  log_info "Attaching to session..."
  tmux_attach_or_switch "$session"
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

recipe_prepend_worktree_prompt() {
  local prompt_body=$1
  cat <<EOF
Read .wizard-task in this worktree to see your assigned PR/issue. Focus only on that item.

$prompt_body
EOF
}

recipe_warn_missing_worktree_panes() {
  local run_dir=$1
  [[ -d "$run_dir" ]] || return 0

  local expected_dirs=()
  while IFS= read -r dir; do
    [[ -n "$dir" ]] && expected_dirs+=("$dir")
  done < <(find "$run_dir" -mindepth 1 -maxdepth 1 -type d ! -name '.*' | sort)

  [[ ${#expected_dirs[@]} -gt 0 ]] || return 0

  local session
  session=$(get_wizard_session)
  [[ -n "$session" ]] || return 0

  local pane_dirs=()
  while IFS= read -r dir; do
    [[ -n "$dir" ]] && pane_dirs+=("$dir")
  done < <(tmux list-panes -t "$session" -F '#{pane_current_path}' 2>/dev/null)

  [[ ${#pane_dirs[@]} -gt 0 ]] || return 0

  local missing=()
  local dir pane_dir found
  for dir in "${expected_dirs[@]}"; do
    found=false
    for pane_dir in "${pane_dirs[@]}"; do
      if [[ "$dir" == "$pane_dir" ]]; then
        found=true
        break
      fi
    done
    if [[ "$found" == "false" ]]; then
      missing+=("$(basename "$dir")")
    fi
  done

  if [[ ${#missing[@]} -gt 0 ]]; then
    log_warn "Missing panes for ${#missing[@]} worktree(s): ${missing[*]}"
  fi
}

recipe_prepare_worktrees() {
  local items_raw=$1
  local worktree_root=$2
  local branch_prefix=$3
  local base_ref=$4

  [[ -n "$items_raw" ]] || die 2 "Items required. Use --items \"pr:123,issue:456\"."

  command -v git &>/dev/null || die 1 "git not found. Install git to use worktree recipes."
  local repo_root
  repo_root=$(git rev-parse --show-toplevel 2>/dev/null) || die 1 "Not in a git repository."
  local original_dir
  original_dir=$(pwd)
  cd "$repo_root" || die 1 "Failed to enter repo root."

  worktree_root="${worktree_root:-.wizard-worktrees}"
  if [[ "$worktree_root" != /* ]]; then
    worktree_root="${repo_root}/${worktree_root}"
  fi
  branch_prefix="${branch_prefix:-wizard}"

  local run_dir
  run_dir="$worktree_root/run-$(date +%Y%m%d-%H%M%S)"
  mkdir -p "$run_dir"

  local resolved_base_ref
  resolved_base_ref=$(recipe_resolve_base_ref "$base_ref")
  [[ -n "$resolved_base_ref" ]] || die 1 "Unable to resolve base ref for worktrees."

  local items=()
  while IFS= read -r token; do
    token=$(echo "$token" | xargs)
    [[ -z "$token" ]] && continue
    items+=("$token")
  done < <(printf '%s\n' "$items_raw" | tr ', ' '\n')

  if [[ ${#items[@]} -eq 0 ]]; then
    die 2 "No valid items found. Use --items \"pr:123,issue:456\"."
  fi

  local item token_type token_number
  for item in "${items[@]}"; do
    read -r token_type token_number < <(recipe_parse_item "$item")
    recipe_create_worktree \
      "$run_dir" \
      "$branch_prefix" \
      "$resolved_base_ref" \
      "$token_type" \
      "$token_number"
  done
  cd "$original_dir" || true

  echo "$run_dir"
}

recipe_parse_item() {
  local raw=$1
  local token
  token=$(echo "$raw" | tr '[:upper:]' '[:lower:]')

  if [[ "$token" =~ ^(pr|issue)[:#-]?([0-9]+)$ ]]; then
    echo "${BASH_REMATCH[1]} ${BASH_REMATCH[2]}"
    return 0
  fi

  die 2 "Invalid item '$raw'. Use pr:123 or issue:456."
}

recipe_resolve_base_ref() {
  local override=$1
  if [[ -n "$override" ]]; then
    echo "$override"
    return
  fi

  local head_ref=""
  head_ref=$(git symbolic-ref -q refs/remotes/origin/HEAD 2>/dev/null | sed 's@^refs/remotes/@@')
  if [[ -n "$head_ref" ]]; then
    echo "$head_ref"
    return
  fi

  head_ref=$(git remote show origin 2>/dev/null | awk '/HEAD branch/ {print "origin/" $NF}')
  if [[ -n "$head_ref" ]]; then
    echo "$head_ref"
    return
  fi

  head_ref=$(git rev-parse --abbrev-ref HEAD 2>/dev/null)
  echo "$head_ref"
}

recipe_unique_branch_name() {
  local base=$1
  local candidate="$base"
  local counter=2

  while git show-ref --verify --quiet "refs/heads/$candidate"; do
    candidate="${base}-${counter}"
    counter=$((counter + 1))
  done

  echo "$candidate"
}

recipe_create_worktree() {
  local run_dir=$1
  local branch_prefix=$2
  local base_ref=$3
  local item_type=$4
  local item_number=$5

  local worktree_path="${run_dir}/${item_type}-${item_number}"
  if [[ -e "$worktree_path" ]]; then
    die 1 "Worktree path already exists: $worktree_path"
  fi

  local branch_base="${branch_prefix}/${item_type}-${item_number}"
  local branch_name
  branch_name=$(recipe_unique_branch_name "$branch_base")

  if [[ "$item_type" == "pr" ]]; then
    command -v gh &>/dev/null || die 3 "gh CLI not found. Install GitHub CLI to use PR items."
    local pr_info remote_url head_ref pr_title pr_url
    pr_info=$(gh pr view "$item_number" --json headRefName,headRepository,title,url --jq '.headRepository.sshUrl + "\t" + .headRefName + "\t" + .title + "\t" + .url')
    remote_url=$(echo "$pr_info" | cut -f1)
    head_ref=$(echo "$pr_info" | cut -f2)
    pr_title=$(echo "$pr_info" | cut -f3)
    pr_url=$(echo "$pr_info" | cut -f4)

    git fetch "$remote_url" "$head_ref" >/dev/null
    git worktree add -b "$branch_name" "$worktree_path" FETCH_HEAD >/dev/null
    recipe_write_task_file "$worktree_path" "$item_type" "$item_number" "$pr_title" "$pr_url"
    return
  fi

  git worktree add -b "$branch_name" "$worktree_path" "$base_ref" >/dev/null

  local issue_title=""
  local issue_url=""
  if command -v gh &>/dev/null; then
    issue_title=$(gh issue view "$item_number" --json title --jq '.title' 2>/dev/null || true)
    issue_url=$(gh issue view "$item_number" --json url --jq '.url' 2>/dev/null || true)
  fi

  recipe_write_task_file "$worktree_path" "$item_type" "$item_number" "$issue_title" "$issue_url"
}

recipe_write_task_file() {
  local worktree_path=$1
  local item_type=$2
  local item_number=$3
  local item_title=$4
  local item_url=$5

  cat > "$worktree_path/.wizard-task" <<EOF
type=$item_type
number=$item_number
title=$item_title
url=$item_url
EOF
}

recipe_list() {
  echo -e "${BOLD}Saved Recipes${NC}"
  echo ""

  if [[ ! -d "$RECIPES_DIR" ]] || [[ -z "$(ls -A "$RECIPES_DIR" 2>/dev/null)" ]]; then
    echo -e "  ${DIM}No recipes saved yet.${NC}"
    echo ""
    echo -e "  Create one with: ${BOLD}wizard recipe save <name>${NC}"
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
    die 2 "Recipe name required. Usage: wizard recipe show <name>"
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
    die 2 "Recipe name required. Usage: wizard recipe delete <name>"
  fi

  local recipe_file="$RECIPES_DIR/${name}.yaml"
  if [[ ! -f "$recipe_file" ]]; then
    die 1 "Recipe not found: $name"
  fi

  rm "$recipe_file"
  log_success "Deleted recipe: $name"
}
