#!/bin/bash
# broadside cleanup - Remove merged worktrees and branches

cmd_cleanup_usage() {
  cat <<EOF
${BOLD}broadside cleanup${NC} - Remove merged worktrees and branches

${BOLD}USAGE${NC}
  broadside cleanup [flags]

${BOLD}FLAGS${NC}
  -n, --dry-run          Show what would be removed without removing
  -f, --force            Remove ALL worktrees (even unmerged)
  -a, --all              Also remove empty run directories
  -d, --dir <path>       Worktree root directory (default: .broadside-worktrees)
  -h, --help             Show this help

${BOLD}EXAMPLES${NC}
  broadside cleanup              # Remove merged worktrees + branches
  broadside cleanup --dry-run    # Preview what would be removed
  broadside cleanup --force      # Remove all worktrees regardless of PR status
  broadside cleanup --all        # Also clean up empty run-* directories
EOF
}

cmd_cleanup() {
  local dry_run=false
  local force=false
  local clean_all=false
  local worktree_root=".broadside-worktrees"

  # Parse flags
  while [[ $# -gt 0 ]]; do
    case $1 in
      -h|--help)
        cmd_cleanup_usage
        exit 0
        ;;
      -n|--dry-run)
        dry_run=true
        shift
        ;;
      -f|--force)
        force=true
        shift
        ;;
      -a|--all)
        clean_all=true
        shift
        ;;
      -d|--dir)
        shift
        worktree_root="$1"
        shift
        ;;
      -*)
        die 2 "Unknown flag: $1. Run 'broadside cleanup --help' for usage."
        ;;
      *)
        shift
        ;;
    esac
  done

  # Resolve worktree root
  if [[ "$worktree_root" != /* ]]; then
    worktree_root="$(pwd)/$worktree_root"
  fi

  if [[ ! -d "$worktree_root" ]]; then
    log_info "No worktree directory found at $worktree_root"
    exit 0
  fi

  echo -e "Scanning ${CYAN}$worktree_root${NC}...\n"

  local removed_worktrees=0
  local removed_branches=0
  local skipped=0

  # Find all worktrees
  while IFS= read -r worktree_path; do
    [[ -z "$worktree_path" ]] && continue
    [[ ! -d "$worktree_path" ]] && continue

    # Skip if not a git worktree
    [[ ! -f "$worktree_path/.git" ]] && continue

    local branch_name
    branch_name=$(git -C "$worktree_path" rev-parse --abbrev-ref HEAD 2>/dev/null || echo "")
    [[ -z "$branch_name" ]] && continue

    local worktree_name
    worktree_name=$(basename "$worktree_path")

    local status_icon status_text can_remove=false pr_info=""

    if [[ "$force" == "true" ]]; then
      can_remove=true
      status_icon="${YELLOW}!${NC}"
      status_text="force remove"
    else
      # Check PR status for this branch
      pr_info=$(cleanup_check_pr_status "$branch_name")
      local pr_state
      pr_state=$(echo "$pr_info" | cut -d'|' -f1)
      local pr_number
      pr_number=$(echo "$pr_info" | cut -d'|' -f2)

      case "$pr_state" in
        MERGED)
          can_remove=true
          status_icon="${GREEN}✓${NC}"
          status_text="PR #$pr_number merged"
          ;;
        OPEN)
          can_remove=false
          status_icon="${YELLOW}○${NC}"
          status_text="PR #$pr_number open"
          ;;
        CLOSED)
          can_remove=false
          status_icon="${RED}✗${NC}"
          status_text="PR #$pr_number closed (not merged)"
          ;;
        *)
          can_remove=false
          status_icon="${DIM}?${NC}"
          status_text="no PR found"
          ;;
      esac
    fi

    if [[ "$can_remove" == "true" ]]; then
      if [[ "$dry_run" == "true" ]]; then
        echo -e "$status_icon $worktree_name (${DIM}$branch_name${NC}) - $status_text ${DIM}→ would remove${NC}"
      else
        echo -e "$status_icon $worktree_name (${DIM}$branch_name${NC}) - $status_text ${DIM}→ removing${NC}"
        cleanup_remove_worktree "$worktree_path" "$branch_name"
        removed_worktrees=$((removed_worktrees + 1))
        removed_branches=$((removed_branches + 1))
      fi
    else
      echo -e "$status_icon $worktree_name (${DIM}$branch_name${NC}) - $status_text ${DIM}→ skipped${NC}"
      skipped=$((skipped + 1))
    fi
  done < <(find "$worktree_root" -mindepth 2 -maxdepth 2 -type d 2>/dev/null || true)

  # Clean up empty run directories
  local removed_dirs=0
  if [[ "$clean_all" == "true" ]]; then
    while IFS= read -r run_dir; do
      [[ -z "$run_dir" ]] && continue
      if [[ -d "$run_dir" ]] && [[ -z "$(ls -A "$run_dir" 2>/dev/null)" ]]; then
        if [[ "$dry_run" == "true" ]]; then
          echo -e "${DIM}Empty directory: $run_dir → would remove${NC}"
        else
          rmdir "$run_dir" 2>/dev/null && removed_dirs=$((removed_dirs + 1))
        fi
      fi
    done < <(find "$worktree_root" -mindepth 1 -maxdepth 1 -type d -name "run-*" 2>/dev/null || true)
  fi

  # Prune git worktree references
  if [[ "$dry_run" != "true" ]]; then
    git worktree prune 2>/dev/null || true
  fi

  # Summary
  echo ""
  if [[ "$dry_run" == "true" ]]; then
    echo -e "${DIM}Dry run - no changes made${NC}"
  else
    local summary=""
    [[ $removed_worktrees -gt 0 ]] && summary+="$removed_worktrees worktree(s)"
    [[ $removed_branches -gt 0 ]] && summary+=", $removed_branches branch(es)"
    [[ $removed_dirs -gt 0 ]] && summary+=", $removed_dirs empty dir(s)"

    if [[ -n "$summary" ]]; then
      log_success "Removed ${summary#, }"
    else
      log_info "Nothing to remove"
    fi
  fi

  if [[ $skipped -gt 0 ]]; then
    echo -e "${DIM}Skipped $skipped (use --force to remove)${NC}"
  fi
}

# Check if branch has a merged PR
cleanup_check_pr_status() {
  local branch_name=$1

  # Requires gh CLI
  if ! command -v gh &>/dev/null; then
    echo "UNKNOWN|"
    return
  fi

  # Query PR for this branch
  local pr_data
  pr_data=$(gh pr list --head "$branch_name" --state all --json number,state --jq '.[0] | "\(.state)|\(.number)"' 2>/dev/null || echo "")

  if [[ -n "$pr_data" ]]; then
    echo "$pr_data"
  else
    echo "NONE|"
  fi
}

# Remove a worktree and its branch
cleanup_remove_worktree() {
  local worktree_path=$1
  local branch_name=$2

  # Remove worktree
  git worktree remove --force "$worktree_path" 2>/dev/null || rm -rf "$worktree_path"

  # Remove branch (local only)
  git branch -D "$branch_name" 2>/dev/null || true
}
