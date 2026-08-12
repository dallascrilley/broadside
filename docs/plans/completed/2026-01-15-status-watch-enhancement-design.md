# Enhanced Status Watch Design

**Date:** 2026-01-15
**Status:** Approved
**GitHub Issue:** [#12 - FEAT-002: Live TUI Dashboard](https://github.com/dallascrilley/broadside/issues/12)

## Overview

Enhance `broadside status --watch` with a "Last Output" column and smoother flicker-free rendering. This replaces the original plan for a separate `broadside monitor` command - YAGNI applied.

## Changes Summary

**File:** `commands/status.sh` (modify existing, no new files)

**New capabilities:**

- Last Output column showing truncated meaningful content from each pane
- Flicker-free double-buffer rendering
- 1-second refresh interval (was 2 seconds)
- Hidden cursor during watch mode

## Architecture

### Data Flow

```
For each pane:
  1. detect_pane_status() → idle/busy/exited (existing)
  2. get_last_output(pane_id, status) → truncated string (new)
  3. Format row with all columns

Build complete table in $buffer variable
Output with: printf '\033[H\033[J%s' "$buffer"
```

### New Function: get_last_output()

Extracts meaningful last output based on pane status:

```bash
get_last_output() {
  local pane_id=$1
  local status=$2
  local max_width=${3:-40}

  # Capture last 15 lines from pane
  local buffer
  buffer=$(tmux capture-pane -t "$pane_id" -p -S -15 2>/dev/null)

  local output=""

  if [[ "$status" == "busy" ]]; then
    # When busy: show last non-empty line (what's happening now)
    output=$(echo "$buffer" | grep -v '^[[:space:]]*$' | tail -1)
  else
    # When idle/exited: skip prompts, find last meaningful output
    output=$(echo "$buffer" | grep -vE '^[[:space:]]*$|^>|^\$|^claude>|Human:|You:' | tail -1)
  fi

  # Truncate with ellipsis if needed
  if [[ ${#output} -gt $max_width ]]; then
    output="${output:0:$((max_width-3))}..."
  fi

  echo "$output"
}
```

**Behavior:**

- Busy panes: Show raw last line (likely mid-response)
- Idle panes: Filter out prompts to show last actual content
- 40-char default width with `...` truncation

### Double-Buffer Rendering

```bash
show_status() {
  local buffer=""

  # Build header
  buffer+="${BOLD}Session:${NC} $session\n\n"
  buffer+="  $(printf '%-20s %-12s %s' 'DIRECTORY' 'STATUS' 'LAST OUTPUT')\n"
  buffer+="  ────────────────────────────────────────────────────────────────────\n"

  # Build each row into buffer...

  # Single atomic output (flicker-free)
  printf '\033[H\033[J'  # cursor home + clear screen
  echo -e "$buffer"
}
```

### Watch Loop

```bash
if [[ "$watch" == "true" ]]; then
  trap 'printf "\033[?25h"; exit 0' INT  # restore cursor on Ctrl+C
  printf '\033[?25l'  # hide cursor during watch
  while true; do
    show_status
    sleep 1
  done
fi
```

### JSON Output

Add `last_output` field to JSON output with proper escaping:

```bash
json_escape() {
  local str="$1"
  str="${str//\\/\\\\}"
  str="${str//\"/\\\"}"
  str="${str//$'\n'/\\n}"
  echo "$str"
}
```

## Output Format

```
Session: broadside-myproject

  DIRECTORY            STATUS       LAST OUTPUT
  ────────────────────────────────────────────────────────────────────
  repo-a               ● idle       I've updated the config file as req...
  repo-b               ● busy       Processing authentication module...
  repo-c               ● idle       Done! All tests passing.

  Total: 3  Idle: 2  Busy: 1  Exited: 0
```

## Acceptance Criteria

- [x] Design: Table shows Directory, Status, Last Output columns
- [ ] Impl: View updates every 1 second (flicker-free)
- [ ] Impl: Ctrl+C exits cleanly (restores cursor)
- [ ] Impl: JSON output includes `last_output` field
- [ ] Impl: Works with current session from state file

## Implementation Notes

- No new files needed - modify `commands/status.sh` only
- Reuse existing `detect_pane_status()` function
- JSON escaping helper goes in `lib/common.sh` (reusable)
