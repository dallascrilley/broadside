# Multi-Provider Launch Implementation Plan

> **For Codex:**  Implement this plan task-by-task.

**Goal:** Allow `broadside launch` to select a model provider via `--codex`, `--gemini`, or `--opencode` flags while keeping Claude as the default.

**Architecture:** Add provider-aware helpers in `lib/common.sh`, then refactor `commands/launch.sh` to parse provider flags, validate models per provider, and build the correct CLI command. Update help text and docs to teach new flags. Apply @designing-before-coding, @validating-inputs, and @simplifying-control-flow to keep the refactor explicit and low-risk.

**Tech Stack:** Bash, tmux, jq

---

### Task 1: Provider Helpers in common.sh

**Files:**
- Create: `tests/provider_helpers.test.sh`
- Modify: `lib/common.sh:7-73`
- Test: `tests/provider_helpers.test.sh`

**Step 1: Write the failing test**

```bash
#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=lib/common.sh
source "$ROOT_DIR/lib/common.sh"

assert_eq() {
  local expected="$1"
  local actual="$2"
  if [[ "$expected" != "$actual" ]]; then
    echo "Expected '$expected' but got '$actual'" >&2
    exit 1
  fi
}

assert_ok() {
  if ! "$@"; then
    echo "Expected success but failed: $*" >&2
    exit 1
  fi
}

assert_fail() {
  if "$@"; then
    echo "Expected failure but succeeded: $*" >&2
    exit 1
  fi
}

assert_ok validate_model_for_provider claude haiku
assert_fail validate_model_for_provider claude gpt-4.1
assert_ok validate_model_for_provider codex gpt-4.1

assert_eq "claude --model haiku" "$(build_provider_command claude haiku)"
assert_eq "codex --model gpt-4.1" "$(build_provider_command codex gpt-4.1)"
```

**Step 2: Run test to verify it fails**

Run: `bash tests/provider_helpers.test.sh`
Expected: `validate_model_for_provider: command not found` (or equivalent missing-function error)

**Step 3: Write minimal implementation**

```bash
# Defaults (exported for subcommands)
export DEFAULT_MODEL="${BROADSIDE_MODEL:-haiku}"
export DEFAULT_PROVIDER="${BROADSIDE_PROVIDER:-claude}"
export DEFAULT_MAX_PANES="${BROADSIDE_MAX_PANES:-8}"

# ... existing code ...

is_valid_claude_model() {
  case $1 in
    haiku|sonnet|opus) return 0 ;;
    *) return 1 ;;
  esac
}

validate_model_for_provider() {
  local provider=$1
  local model=$2

  if [[ "$provider" == "claude" ]]; then
    is_valid_claude_model "$model"
  else
    return 0
  fi
}

build_provider_command() {
  local provider=$1
  local model=$2

  case $provider in
    claude) echo "claude --model $model" ;;
    codex) echo "codex --model $model" ;;
    gemini) echo "gemini --model $model" ;;
    opencode) echo "opencode --model $model" ;;
    *) return 1 ;;
  esac
}

check_provider() {
  local provider=$1

  case $provider in
    claude)
      check_claude
      ;;
    codex)
      command -v codex &>/dev/null || die 3 "Codex CLI not found. Ensure 'codex' is on PATH."
      ;;
    gemini)
      command -v gemini &>/dev/null || die 3 "Gemini CLI not found. Ensure 'gemini' is on PATH."
      ;;
    opencode)
      command -v opencode &>/dev/null || die 3 "OpenCode CLI not found. Ensure 'opencode' is on PATH."
      ;;
    *)
      die 2 "Invalid provider: $provider. Must be claude, codex, gemini, or opencode."
      ;;
  esac
}
```

**Step 4: Run test to verify it passes**

Run: `bash tests/provider_helpers.test.sh`
Expected: PASS

**Step 5: Commit**

```bash
git add lib/common.sh tests/provider_helpers.test.sh
git commit -m "feat(core): add provider helpers"
```

### Task 2: Launch Uses Provider Flags + Command Builder

**Files:**
- Create: `tests/launch_provider_command.test.sh`
- Modify: `commands/launch.sh:4-173`
- Modify: `broadside:115-152`
- Test: `tests/launch_provider_command.test.sh`

**Step 1: Write the failing test**

```bash
#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP_DIR="$(mktemp -d)"
BIN_DIR="$TMP_DIR/bin"
TMUX_LOG="$TMP_DIR/tmux.log"

mkdir -p "$BIN_DIR"

cat > "$BIN_DIR/tmux" <<'TMUX'
#!/bin/bash
echo "tmux $*" >> "$TMUX_LOG"
exit 0
TMUX
chmod +x "$BIN_DIR/tmux"

cat > "$BIN_DIR/codex" <<'CODEX'
#!/bin/bash
exit 0
CODEX
chmod +x "$BIN_DIR/codex"

export PATH="$BIN_DIR:$PATH"
export TMUX_LOG
export HOME="$TMP_DIR/home"
mkdir -p "$HOME"

# shellcheck source=lib/common.sh
source "$ROOT_DIR/lib/common.sh"
# shellcheck source=commands/launch.sh
source "$ROOT_DIR/commands/launch.sh"

BASE_DIR="$TMP_DIR/projects"
mkdir -p "$BASE_DIR/app-one"

cmd_launch "$BASE_DIR" --codex --model gpt-4.1 --no-attach

grep -q "codex --model gpt-4.1" "$TMUX_LOG"
```

**Step 2: Run test to verify it fails**

Run: `bash tests/launch_provider_command.test.sh`
Expected: `Unknown flag: --codex` (or missing provider logic)

**Step 3: Write minimal implementation**

```bash
cmd_launch() {
  local target_dir="."
  local pattern=""
  local model="$DEFAULT_MODEL"
  local provider="$DEFAULT_PROVIDER"
  local max_panes="$DEFAULT_MAX_PANES"
  local sync=true
  local attach=true

  # Parse flags
  while [[ $# -gt 0 ]]; do
    case $1 in
      -h|--help)
        cmd_launch_usage
        exit 0
        ;;
      -p|--pattern)
        pattern="$2"
        shift 2
        ;;
      -m|--model)
        model="$2"
        shift 2
        ;;
      --codex)
        if [[ -n "$provider" && "$provider" != "codex" ]]; then
          die 2 "Only one provider flag may be set."
        fi
        provider="codex"
        shift
        ;;
      --gemini)
        if [[ -n "$provider" && "$provider" != "gemini" ]]; then
          die 2 "Only one provider flag may be set."
        fi
        provider="gemini"
        shift
        ;;
      --opencode)
        if [[ -n "$provider" && "$provider" != "opencode" ]]; then
          die 2 "Only one provider flag may be set."
        fi
        provider="opencode"
        shift
        ;;
      --max)
        max_panes="$2"
        shift 2
        ;;
      --no-sync)
        sync=false
        shift
        ;;
      --no-attach)
        attach=false
        shift
        ;;
      -*)
        die 2 "Unknown flag: $1. Run 'broadside launch --help' for usage."
        ;;
      *)
        target_dir="$1"
        shift
        ;;
    esac
  done

  check_provider "$provider"

  if ! validate_model_for_provider "$provider" "$model"; then
    die 2 "Invalid model: $model. Must be haiku, sonnet, or opus."
  fi

  # Resolve target directory
  target_dir="$(cd "$target_dir" 2>/dev/null && pwd)" || die 1 "Directory not found: $target_dir"

  # ... existing code ...

  # Build provider command with model
  local provider_cmd
  provider_cmd="$(build_provider_command "$provider" "$model")"

  # Create session with first directory
  local first_dir="${dirs[0]}"
  log_verbose "Creating session in: $first_dir"
  tmux new-session -d -s "$session_name" -c "$first_dir" "$provider_cmd"

  # Add panes for remaining directories
  for ((i = 1; i < ${#dirs[@]}; i++)); do
    local dir="${dirs[$i]}"
    log_verbose "Adding pane: $dir"
    tmux split-window -t "$session_name" -c "$dir" "$provider_cmd"
    tmux select-layout -t "$session_name" tiled
  done

  # ... existing code ...
}
```

```bash
  case $cmd in
    launch)
      source "$SCRIPT_DIR/commands/launch.sh"
      cmd_launch "$@"
      ;;
    aggregate)
      check_claude
      source "$SCRIPT_DIR/commands/aggregate.sh"
      cmd_aggregate "$@"
      ;;
```

**Step 4: Run test to verify it passes**

Run: `bash tests/launch_provider_command.test.sh`
Expected: PASS

**Step 5: Commit**

```bash
git add commands/launch.sh broadside tests/launch_provider_command.test.sh
git commit -m "feat(launch): select provider and build command"
```

### Task 3: Persist Provider in Session Metadata + Output

**Files:**
- Create: `tests/session_metadata_provider.test.sh`
- Modify: `commands/launch.sh:141-173`
- Test: `tests/session_metadata_provider.test.sh`

**Step 1: Write the failing test**

```bash
#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP_DIR="$(mktemp -d)"
BIN_DIR="$TMP_DIR/bin"
TMUX_LOG="$TMP_DIR/tmux.log"

mkdir -p "$BIN_DIR"

cat > "$BIN_DIR/tmux" <<'TMUX'
#!/bin/bash
echo "tmux $*" >> "$TMUX_LOG"
exit 0
TMUX
chmod +x "$BIN_DIR/tmux"

cat > "$BIN_DIR/gemini" <<'GEMINI'
#!/bin/bash
exit 0
GEMINI
chmod +x "$BIN_DIR/gemini"

export PATH="$BIN_DIR:$PATH"
export TMUX_LOG
export HOME="$TMP_DIR/home"
mkdir -p "$HOME"

# shellcheck source=lib/common.sh
source "$ROOT_DIR/lib/common.sh"
# shellcheck source=commands/launch.sh
source "$ROOT_DIR/commands/launch.sh"

BASE_DIR="$TMP_DIR/projects"
mkdir -p "$BASE_DIR/app-two"

cmd_launch "$BASE_DIR" --gemini --model gemini-1.5-pro --no-attach

jq -e '.provider == "gemini"' "$HOME/.config/broadside/current-session.json" >/dev/null
```

**Step 2: Run test to verify it fails**

Run: `bash tests/session_metadata_provider.test.sh`
Expected: `jq: error (at ...): null (null) and string ("gemini") cannot be compared` (provider missing)

**Step 3: Write minimal implementation**

```bash
  # Store session metadata for later commands
  ensure_config_dir
  cat > "$CONFIG_DIR/current-session.json" <<EOF
{
  "session": "$session_name",
  "provider": "$provider",
  "model": "$model",
  "directories": $(printf '%s\n' "${dirs[@]}" | jq -R . | jq -s .),
  "sync": $sync,
  "created": "$(date -Iseconds)"
}
EOF

  # Output
  log_success "Created session '${CYAN}$session_name${NC}' with ${#dirs[@]} panes"
  echo ""
  echo -e "  ${DIM}Provider:${NC} $provider"
  echo -e "  ${DIM}Model:${NC}    $model"
```

**Step 4: Run test to verify it passes**

Run: `bash tests/session_metadata_provider.test.sh`
Expected: PASS

**Step 5: Commit**

```bash
git add commands/launch.sh tests/session_metadata_provider.test.sh
git commit -m "feat(launch): persist provider in session"
```

### Task 4: Update CLI Help Text for Provider Flags

**Files:**
- Create: `tests/help_text_provider_flags.test.sh`
- Modify: `commands/launch.sh:4-32`
- Modify: `broadside:22-55`
- Test: `tests/help_text_provider_flags.test.sh`

**Step 1: Write the failing test**

```bash
#!/bin/bash
set -euo pipefail

rg --fixed-strings "--codex" commands/launch.sh broadside >/dev/null
rg --fixed-strings "--gemini" commands/launch.sh broadside >/dev/null
rg --fixed-strings "--opencode" commands/launch.sh broadside >/dev/null
```

**Step 2: Run test to verify it fails**

Run: `bash tests/help_text_provider_flags.test.sh`
Expected: `rg: error: no matches found` (or non-zero exit)

**Step 3: Write minimal implementation**

```bash
${BOLD}FLAGS${NC}
  -p, --pattern <glob>  Directory pattern (e.g., 'packages/*')
  -m, --model <model>   Model name (provider-specific)
  --codex               Use Codex provider
  --gemini              Use Gemini provider
  --opencode            Use OpenCode provider
  --max <n>             Maximum panes (default: 8, or BROADSIDE_MAX_PANES)
  --no-sync             Don't enable synchronized panes
  --no-attach           Don't attach to session after creating
  -h, --help            Show this help
```

```bash
${BOLD}EXAMPLES${NC}
  broadside launch                              # Subdirs of cwd
  broadside launch --codex --model gpt-4.1       # Use Codex provider
  broadside launch --gemini --model gemini-1.5-pro
  broadside launch --opencode --model opencode-1
  broadside launch --model opus --max 4          # 4 panes with Opus
```

```bash
${BOLD}COMMANDS${NC}
  launch [dir]          Spawn a model provider in directories (default: subdirs of cwd)
```

**Step 4: Run test to verify it passes**

Run: `bash tests/help_text_provider_flags.test.sh`
Expected: PASS

**Step 5: Commit**

```bash
git add commands/launch.sh broadside tests/help_text_provider_flags.test.sh
git commit -m "docs(cli): document provider flags in help"
```

### Task 5: Update README + QUICKSTART Examples

**Files:**
- Create: `tests/docs_provider_examples.test.sh`
- Modify: `README.md:23-147`
- Modify: `QUICKSTART.md:21-190`
- Test: `tests/docs_provider_examples.test.sh`

**Step 1: Write the failing test**

```bash
#!/bin/bash
set -euo pipefail

rg --fixed-strings "--codex" README.md QUICKSTART.md >/dev/null
rg --fixed-strings "--gemini" README.md QUICKSTART.md >/dev/null
rg --fixed-strings "--opencode" README.md QUICKSTART.md >/dev/null
```

**Step 2: Run test to verify it fails**

Run: `bash tests/docs_provider_examples.test.sh`
Expected: `rg: error: no matches found` (or non-zero exit)

**Step 3: Write minimal implementation**

```markdown
## Providers

Select which CLI provider runs in each pane:

```bash
broadside launch --codex --model gpt-4.1
broadside launch --gemini --model gemini-1.5-pro
broadside launch --opencode --model opencode-1
```
```

```markdown
### Provider Selection

```bash
broadside launch --codex --model gpt-4.1
broadside launch --gemini --model gemini-1.5-pro
broadside launch --opencode --model opencode-1
```
```

**Step 4: Run test to verify it passes**

Run: `bash tests/docs_provider_examples.test.sh`
Expected: PASS

**Step 5: Commit**

```bash
git add README.md QUICKSTART.md tests/docs_provider_examples.test.sh
git commit -m "docs: add provider examples"
```
