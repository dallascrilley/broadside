#!/bin/bash
# Worktree helpers for broadside recipe commands

recipe_prepend_worktree_prompt() {
  local prompt_body=$1
  cat <<EOF
Read .broadside-task in this worktree to see your assigned PR/issue. Focus only on that item.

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
  session=$(get_broadside_session)
  [[ -n "$session" ]] || return 0

  local pane_dirs=()
  while IFS= read -r dir; do
    [[ -n "$dir" ]] && pane_dirs+=("$dir")
  done < <(tmux list-panes -t "$session" -F '#{pane_current_path}' 2>/dev/null)

  [[ ${#pane_dirs[@]} -gt 0 ]] || return 0

  local missing=()
  local dir pane_dir found
  for dir in "${expected_dirs[@]+"${expected_dirs[@]}"}"; do
    found=false
    for pane_dir in "${pane_dirs[@]+"${pane_dirs[@]}"}"; do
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

  worktree_root="${worktree_root:-.broadside-worktrees}"
  if [[ "$worktree_root" != /* ]]; then
    worktree_root="${repo_root}/${worktree_root}"
  fi
  branch_prefix="${branch_prefix:-broadside}"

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
  for item in "${items[@]+"${items[@]}"}"; do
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

  cat > "$worktree_path/.broadside-task" <<EOF
type=$item_type
number=$item_number
title=$item_title
url=$item_url
EOF
}
