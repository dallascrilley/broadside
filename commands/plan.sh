#!/bin/bash
# wizard plan - Run a multi-session execution plan (JSON)

cmd_plan_usage() {
  cat <<EOF
${BOLD}wizard plan${NC} - Run a multi-session execution plan (JSON)

${BOLD}USAGE${NC}
  wizard plan run [--file <plan.json>]

${BOLD}FLAGS${NC}
  -f, --file <file>    Path to plan JSON (default: docs/reviewrover/latest.json -> .wizard_plan)
  --force              Kill/recreate existing tmux sessions with same names
  --no-prompts         Create sessions/panes but do not send prompts
  -h, --help           Show this help

${BOLD}NOTES${NC}
  • Requires jq and git (for worktree creation)
  • Creates git worktrees as specified by the plan
  • Sends per-pane prompts from plan directory entries
EOF
}

_plan_load_latest() {
  local repo_root
  repo_root=$(git rev-parse --show-toplevel 2>/dev/null) || die 1 "Not in a git repository."
  local latest="$repo_root/docs/reviewrover/latest.json"
  [[ -f "$latest" ]] || die 1 "Plan not found. Provide --file, or create $latest via reviewrover export."
  jq -r '.wizard_plan // empty' "$latest"
}

_plan_git_worktree_add() {
  local repo_root=$1
  local path=$2
  local branch=$3
  local base_ref=$4

  [[ -n "$path" ]] || die 2 "Plan entry missing path"
  [[ -n "$branch" ]] || die 2 "Plan entry missing branch"
  [[ -n "$base_ref" ]] || die 2 "Plan entry missing base_ref"

  mkdir -p "$(dirname "$path")"

  if [[ -d "$path" ]]; then
    if git -C "$path" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
      log_verbose "Worktree exists: $path"
      return 0
    fi
    die 1 "Directory exists but is not a git worktree: $path"
  fi

  if git show-ref --verify --quiet "refs/heads/$branch"; then
    git -C "$repo_root" worktree add "$path" "$branch" >/dev/null
    return 0
  fi

  git -C "$repo_root" worktree add -b "$branch" "$path" "$base_ref" >/dev/null
}

_tmux_send_multiline() {
  local target=$1
  local text=$2
  tmux load-buffer - <<<"$text"
  tmux paste-buffer -t "$target"
  tmux send-keys -t "$target" Enter
}

_plan_launch_session() {
  local session_name=$1
  local provider=$2
  local model=$3
  local sync=$4
  shift 4

  local dirs=("$@")
  [[ ${#dirs[@]} -gt 0 ]] || die 2 "No directories for session $session_name"

  check_provider "$provider"
  validate_model_for_provider "$provider" "$model" || die 2 "Invalid model: $model"

  if tmux has-session -t "$session_name" 2>/dev/null; then
    if [[ "${PLAN_FORCE:-false}" == "true" ]]; then
      tmux kill-session -t "$session_name" 2>/dev/null || true
    else
      die 2 "Session already exists: $session_name (use --force)"
    fi
  fi

  local provider_cmd
  provider_cmd="$(build_provider_command "$provider" "$model")" || die 1 "Failed to build provider command."

  local env_flags=""
  [[ -n "${CLAUDE_CODE_OAUTH_TOKEN:-}" ]] && env_flags="-e CLAUDE_CODE_OAUTH_TOKEN=$CLAUDE_CODE_OAUTH_TOKEN"
  [[ -n "${ANTHROPIC_API_KEY:-}" ]] && env_flags="$env_flags -e ANTHROPIC_API_KEY=$ANTHROPIC_API_KEY"

  local first_dir="${dirs[0]}"
  # shellcheck disable=SC2086
  tmux new-session -d -s "$session_name" -c "$first_dir" $env_flags "$provider_cmd"

  for ((i = 1; i < ${#dirs[@]}; i++)); do
    local dir="${dirs[$i]}"
    # shellcheck disable=SC2086
    tmux split-window -t "$session_name" -c "$dir" $env_flags "$provider_cmd"
    tmux select-layout -t "$session_name" tiled
  done

  tmux select-layout -t "$session_name" tiled
  if [[ "$sync" == "true" ]]; then
    tmux setw -t "$session_name" synchronize-panes on
  fi
}

cmd_plan() {
  if [[ $# -eq 0 ]]; then
    cmd_plan_usage
    exit 0
  fi

  local subcmd=$1
  shift

  case $subcmd in
    -h|--help)
      cmd_plan_usage
      exit 0
      ;;
    run)
      ;;
    *)
      die 2 "Unknown plan command: $subcmd. Run 'wizard plan --help' for usage."
      ;;
  esac

  command -v jq &>/dev/null || die 1 "jq not found. Install jq to use wizard plan."
  command -v git &>/dev/null || die 1 "git not found. Install git to use wizard plan."

  local plan_file=""
  local no_prompts=false
  PLAN_FORCE=false

  while [[ $# -gt 0 ]]; do
    case $1 in
      -h|--help)
        cmd_plan_usage
        exit 0
        ;;
      -f|--file)
        [[ $# -ge 2 ]] || die 2 "Missing value for $1"
        plan_file="$2"
        shift 2
        ;;
      --force)
        PLAN_FORCE=true
        shift
        ;;
      --no-prompts)
        no_prompts=true
        shift
        ;;
      -*)
        die 2 "Unknown flag: $1. Run 'wizard plan --help' for usage."
        ;;
      *)
        die 2 "Unexpected arg: $1. Run 'wizard plan --help' for usage."
        ;;
    esac
  done

  local repo_root
  repo_root=$(git rev-parse --show-toplevel 2>/dev/null) || die 1 "Not in a git repository."

  if [[ -z "$plan_file" ]]; then
    plan_file="$(_plan_load_latest)"
  fi

  [[ -f "$plan_file" ]] || die 1 "Plan file not found: $plan_file"

  local base_ref
  base_ref=$(jq -r '.worktree.base_ref // empty' "$plan_file")
  [[ -n "$base_ref" ]] || die 2 "Plan missing worktree.base_ref"
  git -C "$repo_root" rev-parse --verify "$base_ref" >/dev/null 2>&1 || die 1 "Base ref not found: $base_ref"

  local session_count
  session_count=$(jq -r '.sessions | length' "$plan_file")
  [[ "$session_count" =~ ^[0-9]+$ ]] || die 2 "Invalid plan: sessions length not numeric"
  [[ "$session_count" -gt 0 ]] || die 2 "Plan has no sessions"

  log_info "Running plan: $plan_file ($session_count sessions)"

  local i
  for ((i = 0; i < session_count; i++)); do
    local session_name provider model sync
    session_name=$(jq -r ".sessions[$i].session" "$plan_file")
    provider=$(jq -r ".sessions[$i].provider" "$plan_file")
    model=$(jq -r ".sessions[$i].model" "$plan_file")
    sync=$(jq -r ".sessions[$i].sync" "$plan_file")

    local dir_count
    dir_count=$(jq -r ".sessions[$i].directories | length" "$plan_file")
    [[ "$dir_count" -gt 0 ]] || continue

    log_info "Preparing session: $session_name ($model) with $dir_count worktrees"

    local dirs=()
    local prompts=()

    local j
    for ((j = 0; j < dir_count; j++)); do
      local bucket path branch prompt_file
      bucket=$(jq -r ".sessions[$i].directories[$j].bucket" "$plan_file")
      path=$(jq -r ".sessions[$i].directories[$j].path" "$plan_file")
      branch=$(jq -r ".sessions[$i].directories[$j].branch" "$plan_file")
      prompt_file=$(jq -r ".sessions[$i].directories[$j].prompt_file" "$plan_file")

      [[ -f "$prompt_file" ]] || die 1 "Prompt file not found: $prompt_file"
      _plan_git_worktree_add "$repo_root" "$path" "$branch" "$base_ref"
      printf '%s\n' "bucket: $bucket" "branch: $branch" "prompt_file: $prompt_file" > "$path/.wizard-task"

      dirs+=("$path")
      prompts+=("$prompt_file")
    done

    _plan_launch_session "$session_name" "$provider" "$model" "$sync" "${dirs[@]}"

    if [[ "$no_prompts" == "false" ]]; then
      local panes=()
      while IFS= read -r pid; do
        [[ -n "$pid" ]] && panes+=("$pid")
      done < <(tmux list-panes -t "$session_name" -F '#{pane_id}')

      if [[ ${#panes[@]} -ne ${#prompts[@]} ]]; then
        die 1 "Pane count mismatch for $session_name: panes=${#panes[@]} prompts=${#prompts[@]}"
      fi

      for ((j = 0; j < ${#panes[@]}; j++)); do
        local prompt_text
        prompt_text="$(cat "${prompts[$j]}")"
        _tmux_send_multiline "${panes[$j]}" "$prompt_text"
      done
    fi

    log_success "Session ready: $session_name"
  done

  log_success "Plan complete. Use 'wizard --session <name> status --watch' to monitor each session."
}

