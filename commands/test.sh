#!/bin/bash
# broadside test - Parallel test runner across panes

cmd_test_usage() {
  cat <<EOF
${BOLD}broadside test${NC} - Run test suites in parallel across panes

${BOLD}USAGE${NC}
  broadside test --runner <jest|pytest|go> [flags]
  broadside test aggregate [--run-dir <dir>]

${BOLD}FLAGS${NC}
  --runner <name>      Test runner (jest|pytest|go)
  --dir <path>         Project directory (default: .)
  --max <n>            Max panes (default: BROADSIDE_MAX_PANES)
  --timeout <sec>      Timeout waiting for completion (0 = no timeout)
  --session <name>     Session name override
  --no-attach          Do not attach after launch (default)
  -h, --help           Show this help

${BOLD}NOTES${NC}
  • Results stored under ~/.config/broadside/test-runs/
  • Last run directory stored in ~/.config/broadside/last-test-run
  • Override runner command via:
      BROADSIDE_TEST_JEST_CMD, BROADSIDE_TEST_PYTEST_CMD, BROADSIDE_TEST_GO_CMD
EOF
}

_test_runner_cmd() {
  local runner=$1
  case "$runner" in
    jest) echo "${BROADSIDE_TEST_JEST_CMD:-jest}" ;;
    pytest) echo "${BROADSIDE_TEST_PYTEST_CMD:-pytest}" ;;
    go) echo "${BROADSIDE_TEST_GO_CMD:-go}" ;;
    *) return 1 ;;
  esac
}

_test_discover_jest() {
  local cmd
  cmd="$(_test_runner_cmd jest)"
  $cmd --listTests 2>/dev/null || true
}

_test_discover_pytest() {
  local cmd
  cmd="$(_test_runner_cmd pytest)"
  $cmd --collect-only -q 2>/dev/null || true
}

_test_discover_go() {
  local cmd
  cmd="$(_test_runner_cmd go)"
  local pkg
  local packages
  packages="$($cmd list ./... 2>/dev/null || true)"
  while IFS= read -r pkg; do
    [[ -z "$pkg" ]] && continue
    local test
    while IFS= read -r test; do
      [[ -z "$test" ]] && continue
      echo "${pkg}::${test}"
    done < <($cmd test -list . "$pkg" 2>/dev/null | grep '^Test' || true)
  done <<< "$packages"
}

_test_discover() {
  local runner=$1
  case "$runner" in
    jest) _test_discover_jest ;;
    pytest) _test_discover_pytest ;;
    go) _test_discover_go ;;
    *) return 1 ;;
  esac
}

# Bash 3.x compatible - no namerefs. Test IDs are passed as trailing args:
#   _test_partition "$pane_count" "$run_dir" "${tests[@]+"${tests[@]}"}"
_test_partition() {
  local pane_count=$1
  local run_dir=$2
  shift 2

  local subset_files=()
  local i
  for ((i = 0; i < pane_count; i++)); do
    local file="$run_dir/subset-$i.txt"
    : > "$file"
    subset_files+=("$file")
  done

  local index=0
  local test
  for test in "$@"; do
    local bucket=$((index % pane_count))
    echo "$test" >> "${subset_files[$bucket]}"
    index=$((index + 1))
  done
}

_test_write_script_jest() {
  local script=$1
  local dir=$2
  local subset_file=$3
  local run_dir=$4
  local index=$5
  local cmd
  cmd="$(_test_runner_cmd jest)"

  cat > "$script" <<EOF
#!/bin/bash
set -euo pipefail
cd "$dir"
tests=()
while IFS= read -r t; do
  [[ -n "\$t" ]] && tests+=("\$t")
done < "$subset_file"

if [[ \${#tests[@]} -eq 0 ]]; then
  echo 0 > "$run_dir/status-$index"
  exit 0
fi

"$cmd" --runTestsByPath "\${tests[@]}" --json --outputFile "$run_dir/jest-$index.json"
status=\$?
echo "\$status" > "$run_dir/status-$index"
exit "\$status"
EOF
  chmod +x "$script"
}

_test_write_script_pytest() {
  local script=$1
  local dir=$2
  local subset_file=$3
  local run_dir=$4
  local index=$5
  local cmd
  cmd="$(_test_runner_cmd pytest)"

  cat > "$script" <<EOF
#!/bin/bash
set -euo pipefail
cd "$dir"
tests=()
while IFS= read -r t; do
  [[ -n "\$t" ]] && tests+=("\$t")
done < "$subset_file"

if [[ \${#tests[@]} -eq 0 ]]; then
  echo 0 > "$run_dir/status-$index"
  exit 0
fi

"$cmd" "\${tests[@]}" --junitxml "$run_dir/pytest-$index.xml"
status=\$?
echo "\$status" > "$run_dir/status-$index"
exit "\$status"
EOF
  chmod +x "$script"
}

_test_write_script_go() {
  local script=$1
  local dir=$2
  local subset_file=$3
  local run_dir=$4
  local index=$5
  local cmd
  cmd="$(_test_runner_cmd go)"

  cat > "$script" <<EOF
#!/bin/bash
set -euo pipefail
cd "$dir"
tests=()
while IFS= read -r t; do
  [[ -n "\$t" ]] && tests+=("\$t")
done < "$subset_file"

if [[ \${#tests[@]} -eq 0 ]]; then
  echo 0 > "$run_dir/status-$index"
  exit 0
fi

status=0
for item in "\${tests[@]}"; do
  pkg="\${item%%::*}"
  test="\${item#*::}"
  "$cmd" test "\$pkg" -run "^\$test$" -count=1 -json >> "$run_dir/go-$index.json" || status=\$?
done

echo "\$status" > "$run_dir/status-$index"
exit "\$status"
EOF
  chmod +x "$script"
}

_test_write_script() {
  local runner=$1
  local script=$2
  local dir=$3
  local subset_file=$4
  local run_dir=$5
  local index=$6

  case "$runner" in
    jest) _test_write_script_jest "$script" "$dir" "$subset_file" "$run_dir" "$index" ;;
    pytest) _test_write_script_pytest "$script" "$dir" "$subset_file" "$run_dir" "$index" ;;
    go) _test_write_script_go "$script" "$dir" "$subset_file" "$run_dir" "$index" ;;
    *) return 1 ;;
  esac
}

_test_wait_for_status() {
  local run_dir=$1
  local pane_count=$2
  local timeout=$3
  local start
  start=$(date +%s)

  while true; do
    local done_count=0
    local i
    for ((i = 0; i < pane_count; i++)); do
      [[ -f "$run_dir/status-$i" ]] && done_count=$((done_count + 1))
    done
    if [[ $done_count -eq $pane_count ]]; then
      return 0
    fi
    if [[ "$timeout" -gt 0 ]]; then
      local now
      now=$(date +%s)
      if (( now - start > timeout )); then
        return 1
      fi
    fi
    sleep 1
  done
}

_test_total_from_subsets() {
  local run_dir=$1
  local total=0
  local file
  for file in "$run_dir"/subset-*.txt; do
    [[ -f "$file" ]] || continue
    local count
    count=$(wc -l < "$file" | tr -d ' ')
    total=$((total + count))
  done
  echo "$total"
}

_test_aggregate_jest() {
  local run_dir=$1
  local total=0
  local passed=0
  local failed=0
  local file
  for file in "$run_dir"/jest-*.json; do
    [[ -f "$file" ]] || continue
    local t p f
    t=$(jq -r '.numTotalTests // 0' "$file")
    p=$(jq -r '.numPassedTests // 0' "$file")
    f=$(jq -r '.numFailedTests // 0' "$file")
    total=$((total + t))
    passed=$((passed + p))
    failed=$((failed + f))
  done
  echo "$total $passed $failed"
}

_test_aggregate_pytest_file() {
  local file=$1
  local tests failures errors
  tests=$(grep -o 'tests="[0-9]\+"' "$file" | tr -cd '0-9\n' | awk '{s+=$1} END {print s+0}')
  failures=$(grep -o 'failures="[0-9]\+"' "$file" | tr -cd '0-9\n' | awk '{s+=$1} END {print s+0}')
  errors=$(grep -o 'errors="[0-9]\+"' "$file" | tr -cd '0-9\n' | awk '{s+=$1} END {print s+0}')
  echo "$tests $failures $errors"
}

_test_aggregate_pytest() {
  local run_dir=$1
  local total=0
  local failed=0
  local file
  for file in "$run_dir"/pytest-*.xml; do
    [[ -f "$file" ]] || continue
    local t f e
    read -r t f e < <(_test_aggregate_pytest_file "$file")
    total=$((total + t))
    failed=$((failed + f + e))
  done
  local passed=$((total - failed))
  echo "$total $passed $failed"
}

_test_aggregate_go() {
  local run_dir=$1
  local passed=0
  local failed=0
  local file
  for file in "$run_dir"/go-*.json; do
    [[ -f "$file" ]] || continue
    local p f
    p=$(grep -c '"Action":"pass".*"Test"' "$file" || true)
    f=$(grep -c '"Action":"fail".*"Test"' "$file" || true)
    passed=$((passed + p))
    failed=$((failed + f))
  done
  local total=$((passed + failed))
  echo "$total $passed $failed"
}

_test_aggregate_from_dir() {
  local run_dir=$1
  local runner
  runner=$(cat "$run_dir/runner")
  local total=0
  local passed=0
  local failed=0

  case "$runner" in
    jest)
      read -r total passed failed < <(_test_aggregate_jest "$run_dir")
      ;;
    pytest)
      read -r total passed failed < <(_test_aggregate_pytest "$run_dir")
      ;;
    go)
      read -r total passed failed < <(_test_aggregate_go "$run_dir")
      ;;
    *)
      die 2 "Unknown runner for aggregate: $runner"
      ;;
  esac

  local subset_total
  subset_total=$(_test_total_from_subsets "$run_dir")

  if [[ "$total" -eq 0 && "$subset_total" -gt 0 ]]; then
    total="$subset_total"
    if [[ "$failed" -eq 0 ]]; then
      passed="$subset_total"
    fi
  fi

  jq -n \
    --arg runner "$runner" \
    --arg total "$total" \
    --arg passed "$passed" \
    --arg failed "$failed" \
    '{"runner": $runner, "total": ($total|tonumber), "passed": ($passed|tonumber), "failed": ($failed|tonumber)}'
}

cmd_test_run() {
  local runner=""
  local dir="."
  local max_panes="$DEFAULT_MAX_PANES"
  local timeout=0
  local session_name=""
  local attach=false

  while [[ $# -gt 0 ]]; do
    case $1 in
      --runner)
        [[ $# -ge 2 ]] || die 2 "Missing value for $1"
        runner="$2"
        shift 2
        ;;
      --dir)
        [[ $# -ge 2 ]] || die 2 "Missing value for $1"
        dir="$2"
        shift 2
        ;;
      --max)
        [[ $# -ge 2 ]] || die 2 "Missing value for $1"
        max_panes="$2"
        shift 2
        ;;
      --timeout)
        [[ $# -ge 2 ]] || die 2 "Missing value for $1"
        timeout="$2"
        shift 2
        ;;
      --session)
        [[ $# -ge 2 ]] || die 2 "Missing value for $1"
        session_name="$2"
        shift 2
        ;;
      --no-attach)
        attach=false
        shift
        ;;
      -h|--help)
        cmd_test_usage
        exit 0
        ;;
      *)
        die 2 "Unknown flag: $1. Run 'broadside test --help' for usage."
        ;;
    esac
  done

  if [[ -z "$runner" ]]; then
    die 2 "Missing --runner. Run 'broadside test --help' for usage."
  fi

  if ! _test_runner_cmd "$runner" >/dev/null 2>&1; then
    die 2 "Unknown runner: $runner. Use jest|pytest|go."
  fi

  dir="$(cd "$dir" >/dev/null 2>&1 && pwd)" || die 1 "Directory not found: $dir"

  local tests=()
  while IFS= read -r test; do
    [[ -n "$test" ]] && tests+=("$test")
  done < <(_test_discover "$runner")

  if [[ ${#tests[@]} -eq 0 ]]; then
    die 1 "No tests discovered for runner: $runner"
  fi

  local pane_count=${#tests[@]}
  if [[ "$pane_count" -gt "$max_panes" ]]; then
    pane_count="$max_panes"
  fi
  if [[ "$pane_count" -lt 1 ]]; then
    pane_count=1
  fi

  ensure_config_dir
  local run_dir
  run_dir="$CONFIG_DIR/test-runs/run-$(date +%Y%m%d-%H%M%S)"
  mkdir -p "$run_dir"
  echo "$runner" > "$run_dir/runner"
  echo "$run_dir" > "$CONFIG_DIR/last-test-run"

  _test_partition "$pane_count" "$run_dir" "${tests[@]+"${tests[@]}"}"

  if [[ -z "$session_name" ]]; then
    local base
    base=$(basename "$dir")
    session_name="broadside-test-$base"
  fi

  tmux kill-session -t "$session_name" 2>/dev/null || true
  tmux new-session -d -s "$session_name" -c "$dir"
  local i
  for ((i = 1; i < pane_count; i++)); do
    tmux split-window -t "$session_name" -c "$dir"
    tmux select-layout -t "$session_name" tiled
  done
  tmux select-layout -t "$session_name" tiled

  local panes=()
  while IFS= read -r pane; do
    [[ -n "$pane" ]] && panes+=("$pane")
  done < <(tmux list-panes -t "$session_name" -F '#{pane_id}')

  if [[ ${#panes[@]} -ne "$pane_count" ]]; then
    die 1 "Expected $pane_count panes, found ${#panes[@]}"
  fi

  for ((i = 0; i < pane_count; i++)); do
    local script="$run_dir/pane-$i.sh"
    local subset_file="$run_dir/subset-$i.txt"
    _test_write_script "$runner" "$script" "$dir" "$subset_file" "$run_dir" "$i"
    tmux send-keys -t "${panes[$i]}" bash "$script" C-m
  done

  if ! _test_wait_for_status "$run_dir" "$pane_count" "$timeout"; then
    die 5 "Timeout waiting for test panes"
  fi

  local aggregate
  aggregate=$(_test_aggregate_from_dir "$run_dir")
  echo "$aggregate" > "$run_dir/aggregate.json"

  local total passed failed
  total=$(echo "$aggregate" | jq -r '.total')
  passed=$(echo "$aggregate" | jq -r '.passed')
  failed=$(echo "$aggregate" | jq -r '.failed')

  echo ""
  echo -e "${BOLD}Test Summary${NC}"
  echo -e "  ${DIM}Runner:${NC} $runner"
  echo -e "  ${DIM}Total:${NC}  $total"
  echo -e "  ${DIM}Passed:${NC} $passed"
  echo -e "  ${DIM}Failed:${NC} $failed"
  echo -e "  ${DIM}Run Dir:${NC} $run_dir"
  echo ""

  local status=0
  for ((i = 0; i < pane_count; i++)); do
    local pane_status
    pane_status=$(cat "$run_dir/status-$i")
    if [[ "$pane_status" != "0" ]]; then
      status=1
    fi
  done
  if [[ "$failed" -gt 0 ]]; then
    status=1
  fi

  if $attach; then
    tmux_attach_or_switch "$session_name"
  fi

  return "$status"
}

cmd_test_aggregate() {
  local run_dir=""

  while [[ $# -gt 0 ]]; do
    case $1 in
      --run-dir)
        [[ $# -ge 2 ]] || die 2 "Missing value for $1"
        run_dir="$2"
        shift 2
        ;;
      -h|--help)
        cmd_test_usage
        exit 0
        ;;
      *)
        die 2 "Unknown flag: $1. Run 'broadside test aggregate --help' for usage."
        ;;
    esac
  done

  if [[ -z "$run_dir" ]]; then
    local last_run="$CONFIG_DIR/last-test-run"
    [[ -f "$last_run" ]] || die 1 "No previous test run found."
    run_dir=$(cat "$last_run")
  fi

  [[ -d "$run_dir" ]] || die 1 "Run directory not found: $run_dir"

  local aggregate
  aggregate=$(_test_aggregate_from_dir "$run_dir")
  echo "$aggregate" > "$run_dir/aggregate.json"

  local total passed failed
  total=$(echo "$aggregate" | jq -r '.total')
  passed=$(echo "$aggregate" | jq -r '.passed')
  failed=$(echo "$aggregate" | jq -r '.failed')
  local runner
  runner=$(echo "$aggregate" | jq -r '.runner')

  echo ""
  echo -e "${BOLD}Test Summary${NC}"
  echo -e "  ${DIM}Runner:${NC} $runner"
  echo -e "  ${DIM}Total:${NC}  $total"
  echo -e "  ${DIM}Passed:${NC} $passed"
  echo -e "  ${DIM}Failed:${NC} $failed"
  echo -e "  ${DIM}Run Dir:${NC} $run_dir"
  echo ""

  if [[ "$failed" -gt 0 ]]; then
    return 1
  fi
  return 0
}

cmd_test() {
  ensure_config_dir

  local subcmd="run"
  if [[ $# -gt 0 ]]; then
    case $1 in
      run|aggregate)
        subcmd="$1"
        shift
        ;;
      -h|--help)
        cmd_test_usage
        exit 0
        ;;
    esac
  fi

  case "$subcmd" in
    run)
      cmd_test_run "$@"
      ;;
    aggregate)
      cmd_test_aggregate "$@"
      ;;
    *)
      die 2 "Unknown test command: $subcmd. Run 'broadside test --help' for usage."
      ;;
  esac
}
