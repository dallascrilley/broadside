# tmux-wizard

Deploy AI agents across your codebase in parallel.

```bash
wizard launch ~/projects --model haiku
wizard broadcast "Create README.md if missing"
wizard wait && wizard capture
```

## What is this?

tmux-wizard lets you spawn AI agent instances across multiple directories simultaneously. Run the same prompt across 6 projects at once, capture all outputs, and aggregate results.

**Use cases:**

- Generate READMEs across all your repos
- Audit dependencies in parallel
- Check git status everywhere
- Run security scans across projects
- Parallel feature development with worktrees
- Any bulk AI-powered operation

## Requirements

- [tmux](https://github.com/tmux/tmux) — Terminal multiplexer
- **At least one AI CLI:**
  - [Claude CLI](https://claude.ai/download) — Anthropic's CLI (default)
  - [Codex CLI](https://github.com/openai/codex) — OpenAI's CLI
  - [Gemini CLI](https://github.com/google/gemini-cli) — Google's CLI
  - [OpenCode CLI](https://github.com/opencode/cli) — OpenCode's CLI

## Providers

By default, `wizard launch` runs `claude` in each pane. You can select a different provider:

```bash
wizard launch --codex --model gpt-4.1
wizard launch --gemini --model gemini-1.5-pro
wizard launch --opencode --model opencode-1
```

## Installation

```bash
git clone https://github.com/dallascrilley/tmux-wizard.git
cd tmux-wizard
./install.sh
```

This installs `wizard` to `~/.local/bin/` and copies built-in recipes to `~/.config/tmux-wizard/recipes/`.

## Quick Start

```bash
# Launch Claude in each subdirectory
cd ~/projects
wizard launch

# Send a prompt to ALL panes simultaneously
wizard broadcast "Check if this project has a README. If not, create one."

# Wait for all agents to finish
wizard wait

# Capture outputs
wizard capture

# Get a summary
wizard aggregate --format summary
```

See [QUICKSTART.md](QUICKSTART.md) for more examples.

## Commands

| Command                     | Description                           |
| --------------------------- | ------------------------------------- |
| `wizard launch [dir]`       | Spawn AI agents in directories        |
| `wizard resume`             | Re-attach to existing wizard session  |
| `wizard broadcast <prompt>` | Send prompt to all panes              |
| `wizard dispatch`           | Send unique prompts to each pane      |
| `wizard capture`            | Capture output from panes             |
| `wizard status`             | Show pane status (idle/busy)          |
| `wizard monitor`            | Live dashboard view of all panes      |
| `wizard wait`               | Block until all panes idle            |
| `wizard recipe`             | Manage saved workflows                |
| `wizard plan`               | Run multi-session plan (JSON)         |
| `wizard pipeline`           | Run launch→broadcast→wait→capture→aggregate |
| `wizard aggregate`          | Combine outputs into summary          |
| `wizard report`             | Generate HTML diff report             |
| `wizard cleanup`            | Remove merged worktrees and branches  |
| `wizard events`             | View structured event log             |
| `wizard kill`               | Kill wizard session                   |

Run `wizard <command> --help` for detailed usage.

## Features

### Retry & Recovery

Commands support automatic retry with exponential backoff:

```bash
# Retry failed broadcast up to 3 times
wizard broadcast "Create README" --retries 3

# Retry failed captures
wizard capture --retries 3

# Retry in pipeline
wizard pipeline --retries 3
```

### Workflow Callbacks

Execute commands when workflows complete:

```bash
# Run notification after completion
wizard wait --on-complete 'notify "All agents finished"'

# Chain workflows
wizard pipeline --on-complete 'wizard report --format html'
```

### Event Logging

All wizard operations are logged to `~/.config/tmux-wizard/events.jsonl`:

```bash
# View recent events
wizard events --tail 10

# Filter by type
wizard events --type command

# Watch live
wizard events --follow
```

## Recipes

Save and replay common workflows:

```bash
# List available recipes
wizard recipe list

# Run a built-in recipe
wizard recipe run readme-check

# Save your current session as a recipe
wizard recipe save my-workflow
```

**Built-in recipes:**

- `readme-check` — Create missing README files
- `dep-audit` — Check for outdated/vulnerable dependencies
- `git-status` — Check git status across repos
- `pr-issue-worktrees` — Create worktrees per PR/issue for parallel agents

### PR/issue worktrees

Spin up one worktree per PR/issue and let each agent tackle a different item:

```bash
wizard recipe run pr-issue-worktrees --items "pr:123,issue:456"
```

Optional overrides:

```bash
wizard recipe run pr-issue-worktrees \
  --items "pr:123,issue:456" \
  --worktree-dir .wizard-worktrees \
  --worktree-branch-prefix wizard \
  --worktree-base origin/main
```

### Parallel feature development

For a complete workflow including planning, execution, and PR review, see [Parallel Feature Development Guide](docs/guides/parallel-feature-development.md).

This guide covers:

- Triaging features by file conflicts
- Creating GitHub issues automatically
- Spawning parallel agents per issue
- Batch reviewing and merging PRs

## Models

Choose the right model for your task:

```bash
wizard launch --model haiku   # Fast, cheap (default)
wizard launch --model sonnet  # Balanced
wizard launch --model opus    # Most capable

# Provider-specific models
wizard launch --codex --model gpt-4.1
wizard launch --gemini --model gemini-1.5-pro
```

## Configuration

Environment variables:

- `WIZARD_MODEL` — Default model (default: `haiku`)
- `WIZARD_PROVIDER` — Default provider (default: `claude`)
- `WIZARD_MAX_PANES` — Maximum panes (default: `8`)
- `WIZARD_RECIPES_DIR` — Recipe directory
- `WIZARD_EVENTS_ENABLED` — Enable event logging (default: `true`)

## Examples

### Generate documentation across repos

```bash
cd ~/projects
wizard launch --model haiku
wizard broadcast "Analyze this codebase and create a comprehensive README.md"
wizard wait --timeout 600
wizard capture -o ./docs-output
```

### Security audit

```bash
wizard launch --pattern 'apps/*' --model sonnet
wizard broadcast "Perform a security audit. Check for: hardcoded secrets, SQL injection, XSS vulnerabilities."
wizard wait
wizard aggregate --format summary -o security-report.md
```

### Morning standup prep

```bash
wizard recipe run git-status
# Shows uncommitted work, branch status across all projects
```

## How it works

1. **Launch** creates a tmux session with one pane per directory, each running your chosen AI provider
2. **Broadcast** uses tmux synchronized-panes to send input to all panes at once
3. **Dispatch** sends unique prompts to each pane (e.g., one prompt per directory)
4. **Capture** grabs each pane's scrollback buffer
5. **Aggregate** optionally uses Claude to summarize results
6. **Monitor** provides live dashboard of pane status
7. **Events** logs all operations for debugging and analytics

## Version

Current version: **1.0.0**

## License

MIT
