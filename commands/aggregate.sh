#!/bin/bash
# broadside aggregate - Combine outputs into summary

cmd_aggregate_usage() {
  cat <<EOF
${BOLD}broadside aggregate${NC} - Combine pane outputs into summary

${BOLD}USAGE${NC}
  broadside aggregate [flags]

${BOLD}FLAGS${NC}
  -f, --format <fmt>   Output format: summary, diff, concat (default: summary)
  -i, --input <dir>    Input directory (default: latest broadside-output)
  -o, --output <file>  Output file (default: stdout)
  --json               Output as JSON array
  -h, --help           Show this help

${BOLD}FORMATS${NC}
  summary    Use Claude to summarize all outputs (requires claude)
  diff       Show differences between outputs
  concat     Simple concatenation with headers

${BOLD}EXAMPLES${NC}
  broadside aggregate                              # Summarize latest capture
  broadside aggregate --format diff                # Show differences
  broadside aggregate -i ./broadside-output/20240115  # From specific capture
  broadside aggregate -o summary.md                # Save to file
  broadside aggregate --json                       # Output as JSON array

${BOLD}JSON OUTPUT${NC}
  When using --json, outputs:
    [ { "dir": "/path", "status": "success", "output": "..." }, ... ]

${BOLD}NOTES${NC}
  Run 'broadside capture' first to collect output from panes.
  Only 'summary' needs an AI CLI (it shells out to claude); --json, diff and
  concat run without one.
EOF
}

cmd_aggregate() {
  local format="summary"
  local input_dir=""
  local output_file=""
  local json_output=false

  # Parse flags
  while [[ $# -gt 0 ]]; do
    case $1 in
      -h|--help)
        cmd_aggregate_usage
        exit 0
        ;;
      -f|--format)
        format="$2"
        shift 2
        ;;
      -i|--input)
        input_dir="$2"
        shift 2
        ;;
      -o|--output)
        output_file="$2"
        shift 2
        ;;
      --json)
        json_output=true
        shift
        ;;
      -*)
        die 2 "Unknown flag: $1. Run 'broadside aggregate --help' for usage."
        ;;
      *)
        shift
        ;;
    esac
  done

  # Validate format
  case $format in
    summary|diff|concat) ;;
    *)
      die 2 "Invalid format: $format. Must be summary, diff, or concat."
      ;;
  esac

  # Only the summary format shells out to an AI CLI. --json, diff and concat
  # are pure shell + jq, so they must work on a machine with no claude binary.
  if [[ "$json_output" != "true" && "$format" == "summary" ]]; then
    check_claude
  fi

  # Find input directory
  if [[ -z "$input_dir" ]]; then
    # Find latest broadside-output directory
    input_dir=$(find ./broadside-output -mindepth 1 -maxdepth 1 -type d 2>/dev/null | sort -r | head -1)
    if [[ -z "$input_dir" ]]; then
      die 1 "No captured output found. Run 'broadside capture' first."
    fi
  fi

  if [[ ! -d "$input_dir" ]]; then
    die 1 "Input directory not found: $input_dir"
  fi

  # Check for output files
  local output_files
  output_files=$(find "$input_dir" -name "*.txt" -type f 2>/dev/null)
  if [[ -z "$output_files" ]]; then
    die 1 "No output files found in: $input_dir"
  fi

  local file_count
  file_count=$(echo "$output_files" | wc -l | tr -d ' ')

  # Handle JSON output
  if [[ "$json_output" == "true" ]]; then
    local json_items=()

    for file in "$input_dir"/*.txt; do
      [[ -f "$file" ]] || continue
      local name
      name=$(basename "$file" .txt)

      # Extract directory from file header if present, otherwise use filename
      local dir_path
      dir_path=$(grep "^# Directory:" "$file" 2>/dev/null | sed 's/^# Directory: //' || echo "$name")
      [[ -z "$dir_path" ]] && dir_path="$name"

      local content
      content=$(cat "$file")

      local item
      item=$(build_json_object "$dir_path" "success" "$content")
      json_items+=("$item")
    done

    # Output JSON array
    if [[ -n "$output_file" ]]; then
      output_json_array "${json_items[@]+"${json_items[@]}"}" > "$output_file"
      log_success "Saved to: $output_file"
    else
      output_json_array "${json_items[@]+"${json_items[@]}"}"
    fi

    emit_event_kv "aggregate.completed" "format" "json" "files" "$file_count"
    return
  fi

  log_info "Aggregating $file_count outputs from $input_dir"

  # Run aggregation based on format
  local result
  case $format in
    summary)
      result=$(aggregate_summary "$input_dir")
      ;;
    diff)
      result=$(aggregate_diff "$input_dir")
      ;;
    concat)
      result=$(aggregate_concat "$input_dir")
      ;;
  esac

  # Output
  if [[ -n "$output_file" ]]; then
    echo "$result" > "$output_file"
    log_success "Saved to: $output_file"
  else
    echo "$result"
  fi

  emit_event_kv "aggregate.completed" "format" "$format" "files" "$file_count"
}

aggregate_concat() {
  local input_dir=$1

  for file in "$input_dir"/*.txt; do
    [[ -f "$file" ]] || continue
    local name
    name=$(basename "$file" .txt)

    echo "═══════════════════════════════════════════════════════════════"
    echo "OUTPUT: $name"
    echo "═══════════════════════════════════════════════════════════════"
    cat "$file"
    echo ""
    echo ""
  done
}

aggregate_diff() {
  local input_dir=$1

  # Bash 3.x compatible - no mapfile
  local files=()
  while IFS= read -r f; do
    [[ -n "$f" ]] && files+=("$f")
  done < <(find "$input_dir" -name "*.txt" -type f | sort)

  if [[ ${#files[@]} -lt 2 ]]; then
    echo "Need at least 2 files to diff"
    return
  fi

  echo "# Differences between outputs"
  echo ""

  # Compare each file to the first one
  local baseline="${files[0]}"
  local baseline_name
  baseline_name=$(basename "$baseline" .txt)

  echo "Baseline: $baseline_name"
  echo ""

  for ((i = 1; i < ${#files[@]}; i++)); do
    local file="${files[$i]}"
    local name
    name=$(basename "$file" .txt)

    echo "## $name vs $baseline_name"
    echo ""

    # Simple line-based diff, filtering out metadata
    diff -u <(grep -v '^#' "$baseline") <(grep -v '^#' "$file") | head -50 || true
    echo ""
  done
}

aggregate_summary() {
  local input_dir=$1

  # Build context from all outputs
  local context=""
  for file in "$input_dir"/*.txt; do
    [[ -f "$file" ]] || continue
    local name
    name=$(basename "$file" .txt)

    context+="
=== Output from: $name ===
$(cat "$file")

"
  done

  # Use Claude to summarize
  log_info "Generating summary with Claude..."

  local prompt="Below are outputs from Claude instances running in parallel across multiple directories.

Please provide a concise summary that:
1. Lists what was accomplished in each directory
2. Highlights any errors or issues
3. Notes any patterns or differences between directories

$context

Provide a clear, structured summary."

  # Call Claude CLI for summary
  echo "$prompt" | claude --model claude-3-5-haiku-latest -p 2>/dev/null || {
    log_warn "Claude CLI failed - falling back to concat format"
    aggregate_concat "$input_dir"
  }
}
