# Broadside

Fans one prompt out to a fleet of AI coding agents in tmux panes, then collects their work.

```bash
broadside launch ~/projects --model haiku
broadside broadcast "Create README.md if missing"
broadside wait && broadside capture
```

## What is this?

I kept opening one terminal tab per repo to run the same chore across all of them, so I wrote Broadside. It gives each directory its own tmux pane, starts an AI coding CLI in every pane, sends them all the same prompt, then waits for them to go idle and collects the output into one summary.

Everything runs in a plain tmux session you can attach to, so you watch the agents work instead of waiting on a black box. There is no daemon and no server. The whole thing is Bash on top of `tmux send-keys` and `tmux capture-pane`.

**Use cases:**

- Generate READMEs across all your repos
- Audit dependencies in parallel
- Check git status everywhere
- Run security scans across projects
- Parallel feature development with worktrees
- Any bulk AI-powered operation

## Requirements

- [tmux](https://github.com/tmux/tmux) — Terminal multiplexer
- [jq](https://jqlang.github.io/jq/) — JSON processor (required; `install.sh` fails without it)
- **At least one AI CLI:**
  - [Claude CLI](https://claude.ai/download) — Anthropic's CLI (default)
  - [Codex CLI](https://github.com/openai/codex) — OpenAI's CLI
  - [Gemini CLI](https://github.com/google-gemini/gemini-cli) — Google's CLI
  - [OpenCode CLI](https://github.com/anomalyco/opencode) — OpenCode's CLI

An AI CLI is needed to *run* agents (`launch`, and therefore `broadcast`,
`dispatch`, `pipeline`, `recipe run`). Read-only commands work without one:
`capture`, `status`, `events`, `metrics`, `report`, and `aggregate` in every
format except `--format summary`, which shells out to `claude`.
`broadside <command> --help` always works, with or without any dependency
installed.

Needing no AI CLI is not the same as needing no session. `capture`, `status`
and `report` read a live tmux session and exit `4` when none is running;
`report -i <capture-dir>` renders the repositories recorded in a saved capture
instead, so it works after the session is gone. `events`, `metrics` and
`aggregate` never need a session.

## Providers

By default, `broadside launch` runs `claude` in each pane. You can select a different provider:

```bash
broadside launch --codex --model gpt-4.1
broadside launch --gemini --model gemini-1.5-pro
broadside launch --opencode --model opencode-1
```

## Installation

```bash
git clone https://github.com/dallascrilley/broadside.git
cd broadside
./install.sh
```

This installs `broadside` to `~/.local/bin/` and copies built-in recipes to `~/.config/broadside/recipes/`.

Set `INSTALL_DIR` to install the `broadside` symlink somewhere else:

```bash
INSTALL_DIR=/usr/local/bin ./install.sh
```

`install.sh` warns if the chosen `INSTALL_DIR` is not on your `PATH`.

## Quick Start

```bash
# Launch Claude in each subdirectory
cd ~/projects
broadside launch

# Send a prompt to ALL panes simultaneously
broadside broadcast "Check if this project has a README. If not, create one."

# Wait for all agents to finish
broadside wait

# Capture outputs
broadside capture

# Get a summary
broadside aggregate --format summary
```

See [QUICKSTART.md](QUICKSTART.md) for more examples.

## Commands

| Command                     | Description                           |
| --------------------------- | ------------------------------------- |
| `broadside launch [dir]`       | Spawn AI agents in directories        |
| `broadside resume`             | Re-attach to existing broadside session  |
| `broadside broadcast <prompt>` | Send prompt to all panes              |
| `broadside dispatch`           | Send unique prompts to each pane      |
| `broadside capture`            | Capture output from panes             |
| `broadside status`             | Show pane status (idle/busy)          |
| `broadside monitor`            | Live dashboard view of all panes      |
| `broadside wait`               | Block until all panes idle            |
| `broadside recipe`             | Manage saved workflows                |
| `broadside plan`               | Run multi-session plan (JSON)         |
| `broadside pipeline`           | Run launch→broadcast→wait→capture→aggregate |
| `broadside aggregate`          | Combine outputs into summary          |
| `broadside report`             | Generate HTML diff report             |
| `broadside test`               | Run test suites in parallel           |
| `broadside metrics`            | Show metrics and history              |
| `broadside inject`             | Send context to panes                 |
| `broadside escalations`        | List/view escalated errors            |
| `broadside msg`                | Publish/subscribe messages            |
| `broadside cleanup`            | Remove merged worktrees and branches  |
| `broadside events`             | View structured event log             |
| `broadside completion <shell>` | Print shell completion script (bash/zsh/fish) |
| `broadside kill`               | Kill broadside session                   |

Run `broadside <command> --help` for detailed usage.

Global flags (`--session`, `--dry-run`, `--no-color`, `--events-off`, `--on-complete`,
`-v`, `-q`) must come **before** the subcommand; per-command flags come after it:

```bash
broadside --session my-run capture --json
```

`--dry-run` previews and executes nothing for `launch`, `recipe run` and
`pipeline`: it never creates a tmux session, never sends a prompt to an
existing one, and never blocks in `wait`. A missing provider CLI is reported as
a warning during a preview rather than an error.

```bash
broadside --dry-run pipeline --prompt "Run tests"
```

### Exit codes

- `0` — success
- `1` — general runtime error (missing file, failed operation)
- `2` — usage error (unknown command, unknown flag, missing flag value)
- `3` — missing dependency (provider CLI, `gh`, `gum`/`fzf`)
- `4` — no broadside session found (run `broadside launch` first)
- `5` — timeout (`broadside wait`, `broadside test`)

`broadside status` overloads its exit code in text mode: it exits `0` when every
pane is idle and `1` when at least one pane is busy, which makes it usable in
shell conditionals. With `--json` it always exits `0`.

## Features

### Retry & Recovery

Commands support automatic retry with exponential backoff:

```bash
# Retry failed broadcast up to 3 times
broadside broadcast "Create README" --retries 3

# Retry failed captures
broadside capture --retries 3

# Retry in pipeline
broadside pipeline --prompt "Create README" --retries 3
```

### Workflow Callbacks

Execute commands when workflows complete:

```bash
# Run notification after completion
broadside wait --on-complete 'notify "All agents finished"'

# Chain workflows
broadside pipeline --prompt "Create README" --on-complete 'broadside report -o ./review.html'
```

### Event Logging

All broadside operations are logged to `~/.config/broadside/events.jsonl`:

```bash
# View recent events
broadside events --tail 10

# Filter by type
broadside events --type broadcast.sent

# Watch live
broadside events --follow
```

**Event types:**

| Type | Emitted when |
| ---- | ------------ |
| `session.created` | `launch` starts a session |
| `session.resumed` | `resume` re-attaches to a session |
| `session.killed` | `kill` tears a session down |
| `session.stale_detected` | Recorded session metadata no longer matches tmux |
| `broadcast.sent` | `broadcast` delivers a prompt to the panes |
| `dispatch.sent` | `dispatch` delivers per-pane prompts |
| `capture.completed` | `capture` finishes collecting pane output |
| `aggregate.completed` | `aggregate` finishes, in every format (`summary`, `diff`, `concat`, `--json`) |
| `pane.all_idle` | `wait` observes every pane go idle |
| `pane.operation.retry` | A pane operation is retried after failure |
| `pane.operation.failed` | A pane operation fails after exhausting retries |
| `pipeline.started` | `pipeline` begins |
| `pipeline.completed` | `pipeline` finishes all steps |
| `pipeline.failed` | A `pipeline` step fails |
| `callback.executed` | An `--on-complete` callback runs |

## Recipes

Save and replay common workflows:

```bash
# List available recipes
broadside recipe list

# Run a built-in recipe
broadside recipe run readme-check

# Save your current session as a recipe
broadside recipe save my-workflow
```

**Built-in recipes:**

- `readme-check` — Create missing README files
- `dep-audit` — Check for outdated/vulnerable dependencies
- `git-status` — Check git status across repos
- `pr-issue-worktrees` — Create worktrees per PR/issue for parallel agents

### PR/issue worktrees

Spin up one worktree per PR/issue and let each agent tackle a different item:

```bash
broadside recipe run pr-issue-worktrees --items "pr:123,issue:456"
```

Optional overrides:

```bash
broadside recipe run pr-issue-worktrees \
  --items "pr:123,issue:456" \
  --worktree-dir .broadside-worktrees \
  --worktree-branch-prefix broadside \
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
broadside launch --model haiku   # Fast, cheap (default)
broadside launch --model sonnet  # Balanced
broadside launch --model opus    # Most capable

# Provider-specific models
broadside launch --codex --model gpt-4.1
broadside launch --gemini --model gemini-1.5-pro
```

## Configuration

Environment variables:

- `BROADSIDE_MODEL` — Default model (default: `haiku`)
- `BROADSIDE_PROVIDER` — Default provider (default: `claude`)
- `BROADSIDE_MAX_PANES` — Maximum panes (default: `8`)
- `BROADSIDE_RECIPES_DIR` — Recipe directory
- `BROADSIDE_EVENTS_ENABLED` — Enable event logging (default: `true`)

## Examples

### Generate documentation across repos

```bash
cd ~/projects
broadside launch --model haiku
broadside broadcast "Analyze this codebase and create a comprehensive README.md"
broadside wait --timeout 600
broadside capture -o ./docs-output
```

### Security audit

```bash
broadside launch --pattern 'apps/*' --model sonnet
broadside broadcast "Perform a security audit. Check for: hardcoded secrets, SQL injection, XSS vulnerabilities."
broadside wait
broadside aggregate --format summary -o security-report.md
```

### Morning standup prep

```bash
broadside recipe run git-status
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

## Contributing

Bug reports and pull requests are welcome — see [CONTRIBUTING.md](CONTRIBUTING.md)
for the development setup and the quality gates (`QA_STRICT=1 ./scripts/qa`).

To report a security issue, follow [SECURITY.md](SECURITY.md) instead of opening
a public issue.

## License

MIT. See [LICENSE](LICENSE).
