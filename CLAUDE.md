# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

tmux-wizard is a CLI for deploying Claude CLI instances across multiple directories simultaneously. It's Claude-first (not multi-AI) and every feature must serve an AI-powered use case.

**Core constraint:** Claude CLI must be installed as a dependency.

## Architecture

```
wizard (main entry)
├── lib/common.sh       # Shared utilities, colors, logging, session helpers
└── commands/           # One file per subcommand
    ├── launch.sh       # Spawns tmux panes with Claude
    ├── broadcast.sh    # Sends prompts to all panes
    ├── capture.sh      # Captures pane scrollback
    ├── status.sh       # Shows pane idle/busy status
    ├── wait.sh         # Blocks until all panes idle
    ├── recipe.sh       # Save/run/list workflows
    ├── aggregate.sh    # Combines outputs (uses Claude for summary)
    └── kill.sh         # Kills wizard session
```

Each command file exports a `cmd_<name>` function and `cmd_<name>_usage` for help text. Commands source `lib/common.sh` for shared functionality.

**Session state** is stored in `~/.config/tmux-wizard/current-session.json` after launch.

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
- **Model flag:** Passed to Claude CLI as `--model {model}` (haiku/sonnet/opus)

## Exit Codes

| Code | Meaning                   |
| ---- | ------------------------- |
| 0    | Success                   |
| 1    | General error             |
| 2    | Invalid usage             |
| 3    | Claude CLI not found      |
| 4    | No wizard session active  |
| 5    | Timeout waiting for panes |
