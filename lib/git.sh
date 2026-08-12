#!/bin/bash
# Git-aware directory detection and filters

# Get directories with changes relative to a base branch
# Usage: get_changed_dirs_branch <base_dir> <base_branch> <depth>
get_changed_dirs_branch() {
  local base_dir="$1"
  local base_branch="${2:-main}"
  local depth="${3:-1}"

  local changed_files
  changed_files=$(git -C "$base_dir" diff --name-only "${base_branch}...HEAD" 2>/dev/null) || return 1

  _files_to_dirs "$base_dir" "$changed_files" "$depth"
}

# Get directories with uncommitted changes
# Usage: get_changed_dirs_uncommitted <base_dir> <depth>
get_changed_dirs_uncommitted() {
  local base_dir="$1"
  local depth="${2:-1}"

  local changed_files
  changed_files=$(git -C "$base_dir" status --porcelain 2>/dev/null | awk '{print $NF}') || return 1

  _files_to_dirs "$base_dir" "$changed_files" "$depth"
}

# Map files to parent directories at given depth, dedup
_files_to_dirs() {
  local base_dir="$1"
  local files="$2"
  local depth="$3"

  local dirs=()
  while IFS= read -r file; do
    [[ -z "$file" ]] && continue
    # Extract directory at specified depth
    local dir_path
    dir_path=$(echo "$file" | cut -d'/' -f1-"$depth")
    local full_path="$base_dir/$dir_path"
    [[ -d "$full_path" ]] && dirs+=("$full_path")
  done <<< "$files"

  # Dedup and sort
  printf '%s\n' "${dirs[@]+"${dirs[@]}"}" | sort -u
}

# Filter checks for launch command
# Returns 0 if directory has the specified file
check_filter_has_file() {
  local dir=$1
  local file=$2
  [[ -f "$dir/$file" ]]
}

# Returns 0 if directory is a git repo on the specified branch
check_filter_branch() {
  local dir=$1
  local branch=$2
  local current_branch
  current_branch=$(git -C "$dir" branch --show-current 2>/dev/null) || return 1
  [[ "$current_branch" == "$branch" ]]
}

# Apply all filters to a directory (AND logic)
# Returns 0 if directory passes all filters
check_all_filters() {
  local dir=$1
  shift
  local has_files=("$@")

  # Extract branch filters (passed after a sentinel)
  local branches=()
  local in_branches=false
  local files=()

  for arg in "${has_files[@]}"; do
    if [[ "$arg" == "__BRANCHES__" ]]; then
      in_branches=true
      continue
    fi
    if $in_branches; then
      branches+=("$arg")
    else
      files+=("$arg")
    fi
  done

  # Check file filters (AND logic)
  for file in "${files[@]+"${files[@]}"}"; do
    if ! check_filter_has_file "$dir" "$file"; then
      return 1
    fi
  done

  # Check branch filters (OR logic - directory must be on any one of the specified branches)
  if [[ ${#branches[@]} -gt 0 ]]; then
    local branch_match=false
    for branch in "${branches[@]+"${branches[@]}"}"; do
      if check_filter_branch "$dir" "$branch"; then
        branch_match=true
        break
      fi
    done
    if ! $branch_match; then
      return 1
    fi
  fi

  return 0
}
