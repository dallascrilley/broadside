# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

tmux-wizard is a CLI for deploying AI agent instances across multiple directories simultaneously. It supports multiple AI providers (Claude, Codex, Gemini, OpenCode) and every feature must serve an AI-powered use case.

**Core constraint:** At least one AI CLI must be installed (claude, codex, gemini, or opencode).

**Current version:** 1.0.0

## Architecture

```
wizard (main entry)
├── lib/common.sh       # Shared utilities, colors, logging, session helpers, event logging
└── commands/           # One file per subcommand
    ├── launch.sh       # Spawns tmux panes with AI provider
    ├── resume.sh       # Re-attach to existing session
    ├── broadcast.sh    # Sends prompts to all panes (with retry)
    ├── dispatch.sh     # Sends unique prompts to each pane
    ├── capture.sh      # Captures pane scrollback (with retry)
    ├── status.sh       # Shows pane idle/busy status
    ├── monitor.sh      # Live dashboard view
    ├── wait.sh         # Blocks until all panes idle (with callback)
    ├── recipe.sh       # Save/run/list workflows
    ├── plan.sh         # Run multi-session plans
    ├── pipeline.sh     # Full launch→broadcast→wait→capture→aggregate workflow
    ├── aggregate.sh    # Combines outputs (uses Claude for summary)
    ├── report.sh       # Generate HTML diff reports
    ├── cleanup.sh      # Remove merged worktrees and branches
    ├── events.sh       # View structured event log
    └── kill.sh         # Kills wizard session
```

Each command file exports a `cmd_<name>` function and `cmd_<name>_usage` for help text. Commands source `lib/common.sh` for shared functionality.

**Session state** is stored in `~/.config/tmux-wizard/current-session.json` after launch.

**Event log** is stored in `~/.config/tmux-wizard/events.jsonl` (structured JSONL format).

**Recipes** are YAML files in `~/.config/tmux-wizard/recipes/` or `./recipes/` for built-ins.

## Development Commands

```bash
# Test the CLI locally (without install)
./wizard --help
./wizard launch --help

# Run shellcheck on all scripts
shellcheck wizard lib/common.sh commands/*.sh

# Install to ~/.local/bin
./install.sh
```

## Key Patterns

- **tmux session naming:** Sessions are prefixed `wizard-` followed by the parent directory name
- **Synchronized panes:** Enabled by default so broadcast reaches all panes
- **Idle detection:** Checks pane scrollback for prompt indicators (`>`, `$`, `Human:`)
- **Model flag:** Passed to AI CLI as `--model {model}` (haiku/sonnet/opus for Claude)
- **Provider flag:** Select AI provider with `--claude`, `--codex`, `--gemini`, or `--opencode`
- **Retry with backoff:** Commands support `--retries N` for automatic retry with exponential backoff
- **Event logging:** All operations logged to `~/.config/tmux-wizard/events.jsonl` unless `--events-off`

## Exit Codes

| Code | Meaning                   |
| ---- | ------------------------- |
| 0    | Success                   |
| 1    | General error             |
| 2    | Invalid usage             |
| 3    | Provider CLI not found    |
| 4    | No wizard session active  |
| 5    | Timeout waiting for panes |

## Testing

Tests are located in `tests/` and use bats (Bash Automated Testing System):

```bash
# Run all tests
bats tests/

# Run specific test file
bats tests/test_broadcast.bats
```
