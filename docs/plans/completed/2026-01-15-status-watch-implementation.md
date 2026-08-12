# Status Watch Enhancement - Implementation Plan

**Date:** 2026-01-15
**Design:** [status-watch-enhancement-design.md](./2026-01-15-status-watch-enhancement-design.md)
**GitHub Issue:** [#12](https://github.com/dallascrilley/broadside/issues/12)

## Implementation Phases

### Phase 1: Add JSON Escape Helper to lib/common.sh

**File:** `lib/common.sh`

Add reusable JSON escape function:

```bash
# JSON string escaping for safe output
json_escape() {
  local str="$1"
  str="${str//\\/\\\\}"   # escape backslashes
  str="${str//\"/\\\"}"   # escape quotes
  str="${str//$'\n'/\\n}" # escape newlines
  str="${str//$'\t'/\\t}" # escape tabs
  echo "$str"
}
```

**Verification:** Function exists and escapes test strings correctly.

---

### Phase 2: Add get_last_output() Function

**File:** `commands/status.sh`

Add new function after `detect_pane_status()`:

```bash
# Get last meaningful output from pane based on status
get_last_output() {
  local pane_id=$1
  local status=$2
  local max_width=${3:-40}

  local buffer
  buffer=$(tmux capture-pane -t "$pane_id" -p -S -15 2>/dev/null)

  local output=""

  if [[ "$status" == "busy" ]]; then
    # When busy: show last non-empty line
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

**Verification:** Manual test with active broadside session.

---

### Phase 3: Update Table Header and Row Format

**File:** `commands/status.sh`

Modify `show_status()` function:

1. Update header to include LAST OUTPUT column:

```bash
printf "  %-20s %-10s %s\n" "DIRECTORY" "STATUS" "LAST OUTPUT"
```

2. Update row format to call `get_last_output()`:

```bash
local last_output
last_output=$(get_last_output "$pane_id" "$status")
printf "  %-20s " "$dir_name"
echo -e "$status_icon    $last_output"
```

**Verification:** Output shows three columns correctly aligned.

---

### Phase 4: Implement Double-Buffer Rendering

**File:** `commands/status.sh`

Refactor `show_status()` to build output in buffer variable:

1. Replace direct `echo`/`printf` with buffer concatenation
2. Single output at end: `printf '\033[H\033[J'; echo -e "$buffer"`
3. Update watch loop:
   - Add cursor hide: `printf '\033[?25l'`
   - Add trap for cursor restore: `trap 'printf "\033[?25h"; exit 0' INT`
   - Change sleep from 2 to 1

**Verification:** Watch mode has no flicker, Ctrl+C restores cursor.

---

### Phase 5: Update JSON Output

**File:** `commands/status.sh`

Add `last_output` field to JSON pane objects:

```bash
local escaped_output
escaped_output=$(json_escape "$last_output")
json_panes+="{\"pane_id\":\"$pane_id\",\"directory\":\"$dir_name\",\"path\":\"$pane_path\",\"status\":\"$status\",\"pid\":$pane_pid,\"last_output\":\"$escaped_output\"}"
```

**Verification:** `broadside status --json | jq .` parses correctly with last_output field.

---

### Phase 6: Final Verification & Cleanup

1. Run shellcheck: `shellcheck commands/status.sh lib/common.sh`
2. Test all modes:
   - `broadside status` (single shot with last output)
   - `broadside status --watch` (flicker-free, 1s refresh)
   - `broadside status --json` (includes last_output)
3. Update GitHub issue #12 with completion

---

## Files Changed

| File                 | Change Type                                       |
| -------------------- | ------------------------------------------------- |
| `lib/common.sh`      | Add `json_escape()` function                      |
| `commands/status.sh` | Add `get_last_output()`, refactor `show_status()` |

## Estimated Complexity

- Lines added: ~50
- Lines modified: ~30
- Risk: Low (additive changes to existing working code)
