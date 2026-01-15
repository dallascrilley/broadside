#!/bin/bash
# wizard recipe - Manage saved workflows

cmd_recipe_usage() {
  cat <<EOF
${BOLD}wizard recipe${NC} - Manage saved workflows

${BOLD}USAGE${NC}
  wizard recipe <subcommand> [args]

${BOLD}SUBCOMMANDS${NC}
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

  while [[ $# -gt 0 ]]; do
    case $1 in
      -h|--help)
        echo "Usage: wizard recipe run <name> [--yes]"
        exit 0
        ;;
      -y|--yes)
        yes=true
        shift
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
  model=$(grep '^model:' "$recipe_file" | sed 's/model: *//')
  directory=$(grep '^directory:' "$recipe_file" | sed 's/directory: *//')
  pattern=$(grep '^pattern:' "$recipe_file" | sed 's/pattern: *//' | sed 's/"//g')

  # Extract multiline prompt (everything after "prompt: |" until next key or EOF)
  prompt=$(sed -n '/^prompt:/,/^[a-z]/p' "$recipe_file" | tail -n +2 | grep -v '^[a-z]' | sed 's/^  //')

  # Default directory to current if empty
  directory="${directory:-.}"

  # Show what we're about to do
  echo -e "${BOLD}Recipe:${NC} $name"
  echo -e "  ${DIM}Directory:${NC} $directory"
  echo -e "  ${DIM}Pattern:${NC}   ${pattern:-'(all subdirs)'}"
  echo -e "  ${DIM}Model:${NC}     $model"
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

  # Build launch command
  local launch_args=()
  launch_args+=("$directory")
  launch_args+=("--model" "$model")
  [[ -n "$pattern" ]] && launch_args+=("--pattern" "$pattern")
  launch_args+=("--no-attach")

  # Launch
  log_info "Launching wizard session..."

  # Source and run launch command
  local script_dir
  script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)"
  source "$script_dir/commands/launch.sh"
  cmd_launch "${launch_args[@]}"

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
