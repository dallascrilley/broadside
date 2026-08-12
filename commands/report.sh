#!/bin/bash
# broadside report - Generate HTML diff report across all managed repos

cmd_report_usage() {
  cat <<EOF
${BOLD}broadside report${NC} - Generate HTML diff report

${BOLD}USAGE${NC}
  broadside report [flags]

${BOLD}FLAGS${NC}
  -i, --input <dir>     Read the repository list from a saved capture directory
                        instead of the live session
  -o, --output <file>   Output file (default: ./broadside-report-<timestamp>.html)
  --no-open             Don't open in browser
  -h, --help            Show this help

${BOLD}EXAMPLES${NC}
  broadside report                    # Generate and open HTML report
  broadside report -o ./review.html   # Custom output path
  broadside report --no-open          # Generate without opening
  broadside report -i ./broadside-output/20260201-120000   # From a saved capture

${BOLD}DESCRIPTION${NC}
  Generates an HTML report showing uncommitted changes (staged + unstaged)
  across a set of repositories. Useful for reviewing bulk AI-generated changes
  before committing.

  Without --input this reads the repository list from the live broadside
  session and exits 4 when no session is running. With --input it reads the
  list from the "# Directory:" headers 'broadside capture' writes, so it works
  after the session is gone. Either way the diffs come from each repository's
  current working tree, not from the capture.
EOF
}

# HTML escape special characters
html_escape() {
  local str="$1"
  str="${str//&/&amp;}"
  str="${str//</&lt;}"
  str="${str//>/&gt;}"
  str="${str//\"/&quot;}"
  str="${str//\'/&#39;}"
  echo "$str"
}

# Generate CSS class for diff line
diff_line_class() {
  local line="$1"
  case "$line" in
    "+++"*|"---"*) echo "file-header" ;;
    "@@"*)         echo "line-hunk" ;;
    "+"*)          echo "line-add" ;;
    "-"*)          echo "line-del" ;;
    *)             echo "" ;;
  esac
}

# Generate HTML header
generate_html_header() {
  local session="$1"
  local timestamp="$2"
  cat <<'HTMLHEAD'
<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>Broadside Diff Report</title>
  <style>
    * { box-sizing: border-box; }
    body {
      font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Helvetica, Arial, sans-serif;
      max-width: 1200px;
      margin: 0 auto;
      padding: 20px;
      background: #fff;
      color: #24292e;
    }
    h1 { border-bottom: 1px solid #eaecef; padding-bottom: 10px; }
    .meta { color: #586069; margin-bottom: 20px; }
    .summary { margin-bottom: 30px; }
    .summary table {
      width: 100%;
      border-collapse: collapse;
    }
    .summary th, .summary td {
      text-align: left;
      padding: 8px 12px;
      border: 1px solid #e1e4e8;
    }
    .summary th { background: #f6f8fa; }
    .summary tr:hover { background: #f6f8fa; }
    .stat-add { color: #22863a; }
    .stat-del { color: #cb2431; }
    .repo {
      margin-bottom: 30px;
      border: 1px solid #e1e4e8;
      border-radius: 6px;
      overflow: hidden;
    }
    .repo-header {
      background: #f6f8fa;
      padding: 12px 16px;
      border-bottom: 1px solid #e1e4e8;
      font-weight: 600;
    }
    .repo-header .path { color: #586069; font-weight: normal; font-size: 0.9em; }
    .diff {
      font-family: "SFMono-Regular", Consolas, "Liberation Mono", Menlo, monospace;
      font-size: 12px;
      line-height: 1.5;
      overflow-x: auto;
      margin: 0;
      padding: 0;
    }
    .diff-line {
      display: block;
      padding: 0 10px;
      white-space: pre;
    }
    .line-add { background: #e6ffed; color: #22863a; }
    .line-del { background: #ffeef0; color: #cb2431; }
    .line-hunk { background: #f1f8ff; color: #005cc5; padding: 8px 10px; }
    .file-header { background: #fafbfc; font-weight: bold; padding: 8px 10px; border-top: 1px solid #e1e4e8; }
    .clean-message {
      color: #22863a;
      padding: 20px;
      text-align: center;
      font-size: 1.1em;
    }
    .no-changes { color: #586069; font-style: italic; padding: 16px; }
  </style>
</head>
<body>
HTMLHEAD
  echo "  <h1>Broadside Diff Report</h1>"
  echo "  <p class=\"meta\">Generated: $timestamp | Session: $session</p>"
}

# Generate HTML footer
generate_html_footer() {
  cat <<'HTMLFOOT'
</body>
</html>
HTMLFOOT
}

cmd_report() {
  local output_file=""
  local open_browser=true
  local input_dir=""

  # Flag parsing runs before any session lookup, so an unknown flag is always a
  # usage error (exit 2) rather than "no session" (exit 4).
  while [[ $# -gt 0 ]]; do
    case $1 in
      -h|--help)
        cmd_report_usage
        exit 0
        ;;
      -i|--input)
        [[ $# -ge 2 ]] || die 2 "Missing value for $1"
        input_dir="$2"
        shift 2
        ;;
      -o|--output)
        [[ $# -ge 2 ]] || die 2 "Missing value for $1"
        output_file="$2"
        shift 2
        ;;
      --no-open)
        open_browser=false
        shift
        ;;
      -*)
        die 2 "Unknown flag: $1. Run 'broadside report --help' for usage."
        ;;
      *)
        shift
        ;;
    esac
  done

  local session=""
  local directories=""

  if [[ -n "$input_dir" ]]; then
    # Saved capture: the repository list comes from the "# Directory:" headers
    # written by 'broadside capture', so no tmux session is required.
    [[ -d "$input_dir" ]] || die 1 "Input directory not found: $input_dir"

    directories=$(grep -h '^# Directory: ' "$input_dir"/*.txt 2>/dev/null | sed 's/^# Directory: //' | sort -u) || directories=""
    if [[ -z "$directories" ]]; then
      die 1 "No captured repositories found in: $input_dir. Expected files written by 'broadside capture'."
    fi

    session=$(grep -h '^# Session: ' "$input_dir"/*.txt 2>/dev/null | sed 's/^# Session: //' | head -1) || session=""
    if [[ -z "$session" ]]; then
      session="$(basename "$input_dir") (saved capture)"
    else
      session="$session (saved capture)"
    fi
  else
    require_broadside_session
    session=$(get_broadside_session)

    # Get directories from session state
    local config_file="$CONFIG_DIR/current-session.json"
    if [[ ! -f "$config_file" ]]; then
      die 4 "No session state found. Run 'broadside launch' first."
    fi

    directories=$(jq -r '.directories[]' "$config_file" 2>/dev/null) || directories=""
    if [[ -z "$directories" ]]; then
      die 4 "No directories found in session state."
    fi
  fi

  # Set default output file
  if [[ -z "$output_file" ]]; then
    output_file="./broadside-report-$(date +%Y%m%d-%H%M%S).html"
  fi

  local timestamp
  timestamp=$(date "+%Y-%m-%d %H:%M:%S")

  log_info "Generating diff report..."

  # Collect diff data
  local total_repos=0
  local repos_with_changes=0
  local total_files=0
  local total_additions=0
  local total_deletions=0

  # Arrays to hold per-repo data
  declare -a repo_names=()
  declare -a repo_paths=()
  declare -a repo_files=()
  declare -a repo_adds=()
  declare -a repo_dels=()
  declare -a repo_diffs=()

  while IFS= read -r dir; do
    [[ -z "$dir" ]] && continue
    [[ ! -d "$dir" ]] && continue

    total_repos=$((total_repos + 1))
    local repo_name
    repo_name=$(basename "$dir")

    # Skip repos without commits (empty repos)
    if ! git -C "$dir" rev-parse HEAD &>/dev/null; then
      repo_names+=("$repo_name")
      repo_paths+=("$dir")
      repo_files+=(0)
      repo_adds+=(0)
      repo_dels+=(0)
      repo_diffs+=("")
      continue
    fi

    # Get diff stats
    local stat_output
    stat_output=$(git -C "$dir" diff HEAD --stat 2>/dev/null | tail -1)

    local files_changed=0
    local insertions=0
    local deletions=0

    if [[ -n "$stat_output" ]] && [[ "$stat_output" != *"0 files changed"* ]]; then
      # Parse: "X files changed, Y insertions(+), Z deletions(-)"
      files_changed=$(echo "$stat_output" | grep -oE '[0-9]+ files? changed' | grep -oE '[0-9]+' || echo "0")
      insertions=$(echo "$stat_output" | grep -oE '[0-9]+ insertions?' | grep -oE '[0-9]+' || echo "0")
      deletions=$(echo "$stat_output" | grep -oE '[0-9]+ deletions?' | grep -oE '[0-9]+' || echo "0")

      [[ -z "$files_changed" ]] && files_changed=0
      [[ -z "$insertions" ]] && insertions=0
      [[ -z "$deletions" ]] && deletions=0

      if [[ "$files_changed" -gt 0 ]]; then
        repos_with_changes=$((repos_with_changes + 1))
      fi
    fi

    total_files=$((total_files + files_changed))
    total_additions=$((total_additions + insertions))
    total_deletions=$((total_deletions + deletions))

    # Get full diff
    local diff_output
    diff_output=$(git -C "$dir" diff HEAD 2>/dev/null)

    repo_names+=("$repo_name")
    repo_paths+=("$dir")
    repo_files+=("$files_changed")
    repo_adds+=("$insertions")
    repo_dels+=("$deletions")
    repo_diffs+=("$diff_output")

  done <<< "$directories"

  # Generate HTML
  {
    generate_html_header "$session" "$timestamp"

    # Summary section
    echo "  <div class=\"summary\">"
    echo "    <h2>Summary</h2>"

    if [[ $repos_with_changes -eq 0 ]]; then
      echo "    <p class=\"clean-message\">✨ All clean! No uncommitted changes across $total_repos repositories.</p>"
    else
      echo "    <table>"
      echo "      <thead>"
      echo "        <tr><th>Repository</th><th>Files</th><th>Additions</th><th>Deletions</th></tr>"
      echo "      </thead>"
      echo "      <tbody>"

      for i in "${!repo_names[@]}"; do
        local name="${repo_names[$i]}"
        local files="${repo_files[$i]}"
        local adds="${repo_adds[$i]}"
        local dels="${repo_dels[$i]}"

        if [[ "$files" -gt 0 ]]; then
          echo "        <tr>"
          echo "          <td><a href=\"#repo-$i\">$name</a></td>"
          echo "          <td>$files</td>"
          echo "          <td class=\"stat-add\">+$adds</td>"
          echo "          <td class=\"stat-del\">-$dels</td>"
          echo "        </tr>"
        fi
      done

      echo "        <tr style=\"font-weight: bold; background: #f6f8fa;\">"
      echo "          <td>Total ($repos_with_changes/$total_repos repos)</td>"
      echo "          <td>$total_files</td>"
      echo "          <td class=\"stat-add\">+$total_additions</td>"
      echo "          <td class=\"stat-del\">-$total_deletions</td>"
      echo "        </tr>"
      echo "      </tbody>"
      echo "    </table>"
    fi
    echo "  </div>"

    # Per-repo diff sections
    echo "  <div class=\"repos\">"

    for i in "${!repo_names[@]}"; do
      local name="${repo_names[$i]}"
      local path="${repo_paths[$i]}"
      local files="${repo_files[$i]}"
      local diff="${repo_diffs[$i]}"

      echo "    <div class=\"repo\" id=\"repo-$i\">"
      echo "      <div class=\"repo-header\">$name <span class=\"path\">$path</span></div>"

      if [[ -z "$diff" ]] || [[ "$files" -eq 0 ]]; then
        echo "      <p class=\"no-changes\">No changes</p>"
      else
        echo "      <pre class=\"diff\">"
        while IFS= read -r line || [[ -n "$line" ]]; do
          local css_class
          css_class=$(diff_line_class "$line")
          local escaped_line
          escaped_line=$(html_escape "$line")
          if [[ -n "$css_class" ]]; then
            echo "<span class=\"diff-line $css_class\">$escaped_line</span>"
          else
            echo "<span class=\"diff-line\">$escaped_line</span>"
          fi
        done <<< "$diff"
        echo "      </pre>"
      fi

      echo "    </div>"
    done

    echo "  </div>"

    generate_html_footer

  } > "$output_file"

  log_success "Report generated: $output_file"
  echo ""
  echo -e "  ${DIM}Repositories:${NC} $total_repos ($repos_with_changes with changes)"
  echo -e "  ${DIM}Files changed:${NC} $total_files"
  echo -e "  ${DIM}Additions:${NC} ${GREEN}+$total_additions${NC}"
  echo -e "  ${DIM}Deletions:${NC} ${RED}-$total_deletions${NC}"

  # Open in browser
  if [[ "$open_browser" == "true" ]]; then
    if command -v open &>/dev/null; then
      open "$output_file"
    elif command -v xdg-open &>/dev/null; then
      xdg-open "$output_file"
    fi
  fi
}
