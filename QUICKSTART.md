# Quick Start Guide

Get up and running with tmux-wizard in 5 minutes.

## Install

```bash
git clone https://github.com/dallascrilley/tmux-wizard.git
cd tmux-wizard
./install.sh
```

## Your First Wizard Session

### 1. Navigate to a directory with subdirectories

```bash
cd ~/projects  # or any folder with multiple project folders
```

### 2. Launch Claude in all subdirectories

```bash
wizard launch
```

This creates a tmux session with one pane per subdirectory, each running Claude CLI.

### 3. Send a prompt to ALL panes at once

```bash
wizard broadcast "What does this project do? Give a one-sentence summary."
```

### 4. Watch the magic

All Claude instances process your prompt simultaneously. Use `wizard status` to monitor:

```bash
wizard status --watch
```

### 5. Capture the results

```bash
wizard capture
```

Outputs saved to `./wizard-output/<timestamp>/`

### 6. Clean up

```bash
wizard kill
```

## One-Command Workflow

Use `pipeline` to run the entire workflow in one command:

```bash
wizard pipeline --prompt "Create README.md if missing" --model haiku
```

This automatically runs: launch → broadcast → wait → capture → aggregate

## Common Workflows

### README Generation

```bash
cd ~/projects
wizard launch --model haiku
wizard broadcast "Check if README.md exists. If not, create one with project name, description, install instructions, and usage."
wizard wait --timeout 300
wizard capture
```

Or use the pipeline:

```bash
wizard pipeline --prompt "Check if README.md exists. If not, create one." --model haiku
```

### Dependency Audit

```bash
wizard launch
wizard broadcast "Run 'npm outdated' or equivalent. List any outdated or vulnerable packages."
wizard wait
wizard aggregate --format summary
```

### Git Status Check

```bash
wizard launch
wizard broadcast "Run 'git status'. Report: current branch, uncommitted changes, commits ahead/behind."
wizard wait
wizard capture --stdout
```

### Security Scan

```bash
wizard launch --model sonnet  # Use smarter model for security
wizard broadcast "Scan for security issues: hardcoded secrets, SQL injection, XSS, insecure dependencies."
wizard wait --timeout 600
wizard aggregate -o security-report.md
```

## Using Recipes

Recipes let you save and replay workflows.

### List available recipes

```bash
wizard recipe list
```

### Run a built-in recipe

```bash
wizard recipe run readme-check
wizard recipe run dep-audit
wizard recipe run git-status
```

### Create your own recipe

```bash
# First, launch and configure a session
wizard launch --model haiku --pattern 'packages/*'

# Save it
wizard recipe save my-workflow

# Edit the recipe to add a prompt
nano ~/.config/tmux-wizard/recipes/my-workflow.yaml
```

Recipe format:

```yaml
name: my-workflow
description: My custom workflow
model: haiku
directory: .
pattern: "packages/*"
prompt: |
  Your prompt goes here.
  It can be multiple lines.
```

### Run your recipe

```bash
wizard recipe run my-workflow
```

## Advanced Features

### Resume Existing Session

If you detached from a wizard session, re-attach:

```bash
wizard resume
```

### Send Different Prompts to Each Pane

Use `dispatch` to send unique prompts per pane:

```bash
wizard dispatch  # Interactive: enter prompt for each pane
wizard dispatch --file prompts.txt  # One prompt per line
```

### Live Monitoring

Watch all panes in a live dashboard:

```bash
wizard monitor
```

Shows idle/busy status, last output, and updates in real-time.

### View Event Log

All wizard operations are logged:

```bash
wizard events --tail 20  # Last 20 events
wizard events --type command  # Filter by type
wizard events --follow  # Live tail
```

### Retry Failed Operations

Commands support automatic retry with exponential backoff:

```bash
wizard broadcast "Create README" --retries 3
wizard capture --retries 3
wizard pipeline --retries 3
```

### Workflow Callbacks

Run commands when workflows complete:

```bash
wizard wait --on-complete 'notify "All agents finished"'
wizard pipeline --on-complete 'wizard report --format html'
```

### Cleanup Merged Worktrees

After parallel feature development with worktrees:

```bash
wizard cleanup  # Removes merged worktrees and branches
```

## Tips

### Model Selection

| Model    | Best for                        | Speed  | Cost   |
| -------- | ------------------------------- | ------ | ------ |
| `haiku`  | Bulk operations, simple tasks   | Fast   | Low    |
| `sonnet` | General purpose                 | Medium | Medium |
| `opus`   | Complex analysis, nuanced tasks | Slow   | High   |

```bash
wizard launch --model haiku   # Default, good for most bulk ops
wizard launch --model opus    # For complex tasks
```

### Provider Selection

By default, `wizard launch` runs Claude CLI (`claude`). You can select a different provider:

```bash
wizard launch --codex --model gpt-4.1
wizard launch --gemini --model gemini-1.5-pro
wizard launch --opencode --model opencode-1
```

### Pattern Matching

Target specific directories:

```bash
wizard launch --pattern 'apps/*'        # Only apps/ subdirs
wizard launch --pattern 'packages/*'    # Only packages/ subdirs
wizard launch --pattern '*-service'     # Dirs ending in -service
```

### Limit Panes

Don't overwhelm your terminal:

```bash
wizard launch --max 4  # Only 4 panes instead of default 6
```

### Scripted Usage

Chain commands for automation:

```bash
wizard launch --model haiku --no-attach
wizard broadcast -y "Generate README"
wizard wait --timeout 300 --on-complete 'wizard aggregate --format summary -o report.md'
wizard capture -o ./output
wizard kill -y
```

Or use pipeline for simpler automation:

```bash
wizard pipeline \
  --prompt "Generate README" \
  --model haiku \
  --retries 3 \
  --on-complete 'notify "Workflow complete"'
```

### Output Formats

```bash
wizard aggregate --format summary  # Claude summarizes all outputs
wizard aggregate --format diff     # Show differences between outputs
wizard aggregate --format concat   # Simple concatenation
wizard report --format html        # HTML diff report with syntax highlighting
```

## Troubleshooting

### "Claude CLI not found"

Install from: https://claude.ai/download

Or use a different provider:

```bash
wizard launch --codex --model gpt-4.1
wizard launch --gemini --model gemini-1.5-pro
```

### "No wizard session active"

Run `wizard launch` first, or use `wizard resume` if you detached.

### Panes stuck as "busy"

Claude might be processing. Use `wizard monitor` for live view, or `wizard wait --timeout 60` with a timeout.

### Check what went wrong

View event log for debugging:

```bash
wizard events --tail 50
wizard events --type error
```

## Next Steps

- Explore `wizard <command> --help` for all options
- Create custom recipes for your common workflows
- Check the [README](README.md) for more examples
