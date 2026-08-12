#!/bin/bash
# broadside plan - Run a multi-session execution plan (JSON)

cmd_plan_usage() {
  cat <<EOF
${BOLD}broadside plan${NC} - Run a multi-session execution plan (JSON)

${BOLD}USAGE${NC}
  broadside plan run [--file <plan.json>]

${BOLD}FLAGS${NC}
  -f, --file <file>    Path to plan JSON (default: docs/reviewrover/latest.json -> .broadside_plan)
  --force              Kill/recreate existing tmux sessions with same names
  --no-prompts         Create sessions/panes but do not send prompts
  -h, --help           Show this help

${BOLD}NOTES${NC}
  • Requires jq and git (for worktree creation)
  • Creates git worktrees as specified by the plan
  • Supports both session item formats:
    - sessions[].directories[] (legacy ReviewRover format)
    - sessions[].tasks[] (generic format)
EOF
}

_plan_load_latest() {
  local repo_root
  repo_root=$(git rev-parse --show-toplevel 2>/dev/null) || die 1 "Not in a git repository."
  local latest="$repo_root/docs/reviewrover/latest.json"
  [[ -f "$latest" ]] || die 1 "Plan not found. Provide --file, or create $latest via reviewrover export."
  jq -r '.broadside_plan // empty' "$latest"
}

_plan_abs_path() {
  local repo_root=$1
  local plan_dir=$2
  local raw=$3

  if [[ -z "$raw" ]]; then
    echo ""
    return
  fi

  if [[ "$raw" == /* ]]; then
    echo "$raw"
    return
  fi

  # Prefer plan-relative paths, then repo-root-relative.
  # If neither exists yet, return plan-relative for clearer error messages.
  local plan_candidate="$plan_dir/$raw"
  local repo_candidate="$repo_root/$raw"

  if [[ -f "$plan_candidate" ]]; then
    echo "$plan_candidate"
    return
  fi

  if [[ -f "$repo_candidate" ]]; then
    echo "$repo_candidate"
    return
  fi

  echo "$plan_candidate"
}

_plan_abs_dir() {
  local repo_root=$1
  local raw=$2

  if [[ -z "$raw" ]]; then
    echo ""
    return
  fi

  if [[ "$raw" == /* ]]; then
    echo "$raw"
    return
  fi

  echo "$repo_root/$raw"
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

_plan_session_item_count() {
  local plan_file=$1
  local session_index=$2
  jq -r ".sessions[$session_index].tasks // .sessions[$session_index].directories // [] | length" "$plan_file"
}

_plan_session_item_field() {
  local plan_file=$1
  local session_index=$2
  local item_index=$3
  local key=$4

  if jq -e ".sessions[$session_index].tasks" "$plan_file" >/dev/null 2>&1; then
    jq -r ".sessions[$session_index].tasks[$item_index].$key // empty" "$plan_file"
    return
  fi

  jq -r ".sessions[$session_index].directories[$item_index].$key // empty" "$plan_file"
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
      die 2 "Unknown plan command: $subcmd. Run 'broadside plan --help' for usage."
      ;;
  esac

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
        die 2 "Unknown flag: $1. Run 'broadside plan --help' for usage."
        ;;
      *)
        die 2 "Unexpected arg: $1. Run 'broadside plan --help' for usage."
        ;;
    esac
  done

  # Dependency checks run after flag parsing so that `plan run --help` prints
  # help instead of failing on a missing dependency.
  command -v git &>/dev/null || die 1 "git not found. Install git to use broadside plan."

  local repo_root
  repo_root=$(git rev-parse --show-toplevel 2>/dev/null) || die 1 "Not in a git repository."

  if [[ -z "$plan_file" ]]; then
    plan_file="$(_plan_load_latest)"
  fi

  [[ -f "$plan_file" ]] || die 1 "Plan file not found: $plan_file"
  local plan_dir
  plan_dir="$(cd "$(dirname "$plan_file")" >/dev/null 2>&1 && pwd)" || die 1 "Unable to resolve plan directory."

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

    [[ -n "$session_name" && "$session_name" != "null" ]] || die 2 "Plan session missing 'session' name (index=$i)"

    if [[ -z "$provider" || "$provider" == "null" ]]; then
      provider="$DEFAULT_PROVIDER"
    fi
    if [[ -z "$model" || "$model" == "null" ]]; then
      model="$DEFAULT_MODEL"
    fi
    if [[ -z "$sync" || "$sync" == "null" ]]; then
      sync="true"
    fi

    local item_count
    item_count="$(_plan_session_item_count "$plan_file" "$i")"
    [[ "$item_count" =~ ^[0-9]+$ ]] || die 2 "Invalid plan: session item count not numeric"
    [[ "$item_count" -gt 0 ]] || continue

    log_info "Preparing session: $session_name ($model) with $item_count worktrees"

    # Dry-run: show what would happen without creating worktrees or sessions
    if is_dry_run; then
      log_dry_run "Would launch session '$session_name' ($provider/$model) with $item_count worktrees"
      for ((j = 0; j < item_count; j++)); do
        local path
        path="$(_plan_session_item_field "$plan_file" "$i" "$j" "path")"
        local path_abs
        path_abs="$(_plan_abs_dir "$repo_root" "$path")"
        log_dry_run "  Pane $((j + 1)): ${path_abs:-$path}"
      done
      continue
    fi

    local dirs=()
    local prompt_texts=()

    local j
    for ((j = 0; j < item_count; j++)); do
      local task_id bucket path branch prompt_file prompt_inline
      task_id="$(_plan_session_item_field "$plan_file" "$i" "$j" "id")"
      bucket="$(_plan_session_item_field "$plan_file" "$i" "$j" "bucket")"
      path="$(_plan_session_item_field "$plan_file" "$i" "$j" "path")"
      branch="$(_plan_session_item_field "$plan_file" "$i" "$j" "branch")"
      prompt_file="$(_plan_session_item_field "$plan_file" "$i" "$j" "prompt_file")"
      prompt_inline="$(_plan_session_item_field "$plan_file" "$i" "$j" "prompt")"

      # ReviewRover plans use bucket; treat it as a stable task id when id is absent.
      if [[ -z "$task_id" && -n "$bucket" ]]; then
        task_id="$bucket"
      fi
      [[ -n "$task_id" ]] || task_id="task-$((j + 1))"

      local path_abs
      path_abs="$(_plan_abs_dir "$repo_root" "$path")"
      [[ -n "$path_abs" ]] || die 2 "Plan entry missing path"

      local prompt_file_abs
      prompt_file_abs="$(_plan_abs_path "$repo_root" "$plan_dir" "$prompt_file")"

      if [[ "$no_prompts" == "false" ]]; then
        if [[ -n "$prompt_file_abs" ]]; then
          [[ -f "$prompt_file_abs" ]] || die 1 "Prompt file not found: $prompt_file_abs"
        elif [[ -z "$prompt_inline" ]]; then
          die 2 "Plan task missing prompt: provide prompt or prompt_file (task_id=$task_id)"
        fi
      fi

      _plan_git_worktree_add "$repo_root" "$path_abs" "$branch" "$base_ref"

      jq -n \
        --arg session "$session_name" \
        --arg provider "$provider" \
        --arg model "$model" \
        --arg task_id "$task_id" \
        --arg bucket "$bucket" \
        --arg branch "$branch" \
        --arg prompt_file "$prompt_file_abs" \
        --arg plan_file "$plan_file" \
        '{session:$session,provider:$provider,model:$model,task_id:$task_id,bucket:(if $bucket=="" then null else $bucket end),branch:$branch,prompt_file:(if $prompt_file=="" then null else $prompt_file end),plan_file:$plan_file}' \
        > "$path_abs/.broadside-task"

      dirs+=("$path_abs")
      if [[ "$no_prompts" == "false" ]]; then
        if [[ -n "$prompt_file_abs" ]]; then
          prompt_texts+=("$(cat "$prompt_file_abs")")
        else
          prompt_texts+=("$prompt_inline")
        fi
      fi
    done

    _plan_launch_session "$session_name" "$provider" "$model" "$sync" "${dirs[@]+"${dirs[@]}"}"

    if [[ "$no_prompts" == "false" ]]; then
      local panes=()
      while IFS= read -r pid; do
        [[ -n "$pid" ]] && panes+=("$pid")
      done < <(tmux list-panes -t "$session_name" -F '#{pane_id}')

      if [[ ${#panes[@]} -ne ${#prompt_texts[@]} ]]; then
        die 1 "Pane count mismatch for $session_name: panes=${#panes[@]} prompts=${#prompt_texts[@]}"
      fi

      for ((j = 0; j < ${#panes[@]}; j++)); do
        _tmux_send_multiline "${panes[$j]}" "${prompt_texts[$j]}"
      done
    fi

    log_success "Session ready: $session_name"
  done

  log_success "Plan complete. Use 'broadside --session <name> status --watch' to monitor each session."
}
