# CODEX.md

This file provides guidance to Codex CLI when working with code in this repository.

## Project Overview

Broadside is a CLI for deploying AI agent instances across multiple directories simultaneously. It supports multiple AI providers including Codex (OpenAI), Claude (Anthropic), Gemini (Google), and OpenCode.

**Current version:** 1.0.0

## Quick Architecture Reference

- **Entry point:** `broadside` (main CLI script)
- **Core library:** `lib/common.sh` (shared utilities, logging, session management)
- **Commands:** `commands/*.sh` (one file per subcommand)
- **Config dir:** `~/.config/broadside/`
- **Event log:** `~/.config/broadside/events.jsonl`
- **Session state:** `~/.config/broadside/current-session.json`

## Available Commands

| Command | Purpose | File |
|---------|---------|------|
| launch | Spawn AI agents in tmux panes | commands/launch.sh |
| resume | Re-attach to existing session | commands/resume.sh |
| broadcast | Send same prompt to all panes | commands/broadcast.sh |
| dispatch | Send unique prompts to each pane | commands/dispatch.sh |
| capture | Capture pane scrollback | commands/capture.sh |
| status | Show pane status | commands/status.sh |
| monitor | Live dashboard view | commands/monitor.sh |
| wait | Block until all panes idle | commands/wait.sh |
| recipe | Manage workflows | commands/recipe.sh |
| plan | Run multi-session plans | commands/plan.sh |
| pipeline | Full workflow automation | commands/pipeline.sh |
| aggregate | Summarize outputs | commands/aggregate.sh |
| report | Generate HTML reports | commands/report.sh |
| cleanup | Clean worktrees/branches | commands/cleanup.sh |
| events | View event log | commands/events.sh |
| kill | Terminate session | commands/kill.sh |

## Development Workflow

```bash
# Test locally
./broadside --help
./broadside launch --help

# Lint
shellcheck broadside lib/common.sh commands/*.sh

# Install
./install.sh

# Run tests
bats tests/
```

## Code Patterns

### Command Structure

Each command file follows this pattern:

```bash
#!/bin/bash
source "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"

cmd_<name>_usage() {
  cat <<EOF
Usage: broadside <name> [flags]
...
EOF
}

cmd_<name>() {
  # Parse flags
  # Validate inputs
  # Execute logic
  # Log events
}
```

### Event Logging

Use `log_event` to record operations:

```bash
log_event "command" "{\"cmd\": \"broadcast\", \"panes\": $pane_count}"
```

### Error Handling

Use `die` for fatal errors with appropriate exit codes:

```bash
[[ -f "$file" ]] || die 2 "File not found: $file"
```

### Retry Pattern

Commands that interact with panes should support `--retries`:

```bash
retry_with_backoff() {
  local max_attempts=$1
  local cmd_func=$2
  # Implementation in lib/common.sh
}
```

## Testing

Tests use bats framework:

```bash
# Test file structure
tests/
├── test_broadcast.bats
├── test_capture.bats
├── test_launch.bats
└── helpers.bash
```

## Key Design Decisions

1. **Multi-provider support:** No hard dependency on Claude CLI; user chooses provider
2. **Event logging:** All operations logged to JSONL for debugging and analytics
3. **Retry/recovery:** Automatic retry with exponential backoff for network operations
4. **Callbacks:** `--on-complete` flag for workflow chaining
5. **Dry-run mode:** `--dry-run` flag previews actions without executing

## Configuration

Environment variables (all optional):

- `BROADSIDE_MODEL` — Default model (default: `haiku`)
- `BROADSIDE_PROVIDER` — Default provider (default: `claude`)
- `BROADSIDE_MAX_PANES` — Maximum panes (default: `8`)
- `BROADSIDE_RECIPES_DIR` — Recipe directory
- `BROADSIDE_EVENTS_ENABLED` — Enable event logging (default: `true`)

## Exit Codes

| Code | Meaning |
|------|---------|
| 0 | Success |
| 1 | General error |
| 2 | Invalid usage |
| 3 | Provider CLI not found |
| 4 | No broadside session active |
| 5 | Timeout waiting for panes |

## Useful Commands for Development

```bash
# Find all TODO comments
grep -r "TODO" commands/ lib/

# List all functions
grep -r "^[a-z_]*() {" lib/ commands/

# Check for bashisms
checkbashisms broadside lib/common.sh commands/*.sh

# Find hardcoded paths
grep -r "/Users\|/home" . --exclude-dir=.git
```

## Recent Changes (v1.0.0)

- ✅ Multi-provider support (Codex, Gemini, OpenCode)
- ✅ Session resume capability
- ✅ Retry/recovery with exponential backoff
- ✅ Workflow completion callbacks
- ✅ Structured event logging
- ✅ Live monitoring dashboard
- ✅ HTML diff reports
- ✅ Worktree cleanup automation
- ✅ Pipeline orchestration
- ✅ Dispatch (unique prompts per pane)

## License

MIT
