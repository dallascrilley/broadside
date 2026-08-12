# Broadside Quick Start

Fan one prompt out to a fleet of AI coding agents in tmux panes, then collect their work. This guide gets you there in 5 minutes.

## Install

```bash
git clone https://github.com/dallascrilley/broadside.git
cd broadside
./install.sh
```

## Your First Broadside Session

### 1. Navigate to a directory with subdirectories

```bash
cd ~/projects  # or any folder with multiple project folders
```

### 2. Launch Claude in all subdirectories

```bash
broadside launch
```

This creates a tmux session with one pane per subdirectory, each running Claude CLI.

### 3. Send a prompt to ALL panes at once

```bash
broadside broadcast "What does this project do? Give a one-sentence summary."
```

### 4. Watch the magic

All Claude instances process your prompt simultaneously. Use `broadside status` to monitor:

```bash
broadside status --watch
```

### 5. Capture the results

```bash
broadside capture
```

Outputs saved to `./broadside-output/<timestamp>/`

### 6. Clean up

```bash
broadside kill
```

## One-Command Workflow

Use `pipeline` to run the entire workflow in one command:

```bash
broadside pipeline --prompt "Create README.md if missing" --model haiku
```

This automatically runs: launch → broadcast → wait → capture → aggregate

## Common Workflows

### README Generation

```bash
cd ~/projects
broadside launch --model haiku
broadside broadcast "Check if README.md exists. If not, create one with project name, description, install instructions, and usage."
broadside wait --timeout 300
broadside capture
```

Or use the pipeline:

```bash
broadside pipeline --prompt "Check if README.md exists. If not, create one." --model haiku
```

### Dependency Audit

```bash
broadside launch
broadside broadcast "Run 'npm outdated' or equivalent. List any outdated or vulnerable packages."
broadside wait
broadside aggregate --format summary
```

### Git Status Check

```bash
broadside launch
broadside broadcast "Run 'git status'. Report: current branch, uncommitted changes, commits ahead/behind."
broadside wait
broadside capture --stdout
```

### Security Scan

```bash
broadside launch --model sonnet  # Use smarter model for security
broadside broadcast "Scan for security issues: hardcoded secrets, SQL injection, XSS, insecure dependencies."
broadside wait --timeout 600
broadside aggregate -o security-report.md
```

## Using Recipes

Recipes let you save and replay workflows.

### List available recipes

```bash
broadside recipe list
```

### Run a built-in recipe

```bash
broadside recipe run readme-check
broadside recipe run dep-audit
broadside recipe run git-status
```

### Create your own recipe

```bash
# First, launch and configure a session
broadside launch --model haiku --pattern 'packages/*'

# Save it
broadside recipe save my-workflow

# Edit the recipe to add a prompt
nano ~/.config/broadside/recipes/my-workflow.yaml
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
broadside recipe run my-workflow
```

## Advanced Features

### Resume Existing Session

If you detached from a broadside session, re-attach:

```bash
broadside resume
```

### Send Different Prompts to Each Pane

Use `dispatch` to send unique prompts per pane:

```bash
broadside dispatch  # Interactive: enter prompt for each pane
broadside dispatch --file prompts.txt  # One prompt per line
```

### Live Monitoring

Watch all panes in a live dashboard:

```bash
broadside monitor
```

Shows idle/busy status, last output, and updates in real-time.

### View Event Log

All broadside operations are logged:

```bash
broadside events --tail 20  # Last 20 events
broadside events --type command  # Filter by type
broadside events --follow  # Live tail
```

### Retry Failed Operations

Commands support automatic retry with exponential backoff:

```bash
broadside broadcast "Create README" --retries 3
broadside capture --retries 3
broadside pipeline --retries 3
```

### Workflow Callbacks

Run commands when workflows complete:

```bash
broadside wait --on-complete 'notify "All agents finished"'
broadside pipeline --on-complete 'broadside report --format html'
```

### Cleanup Merged Worktrees

After parallel feature development with worktrees:

```bash
broadside cleanup  # Removes merged worktrees and branches
```

## Tips

### Model Selection

| Model    | Best for                        | Speed  | Cost   |
| -------- | ------------------------------- | ------ | ------ |
| `haiku`  | Bulk operations, simple tasks   | Fast   | Low    |
| `sonnet` | General purpose                 | Medium | Medium |
| `opus`   | Complex analysis, nuanced tasks | Slow   | High   |

```bash
broadside launch --model haiku   # Default, good for most bulk ops
broadside launch --model opus    # For complex tasks
```

### Provider Selection

By default, `broadside launch` runs Claude CLI (`claude`). You can select a different provider:

```bash
broadside launch --codex --model gpt-4.1
broadside launch --gemini --model gemini-1.5-pro
broadside launch --opencode --model opencode-1
```

### Pattern Matching

Target specific directories:

```bash
broadside launch --pattern 'apps/*'        # Only apps/ subdirs
broadside launch --pattern 'packages/*'    # Only packages/ subdirs
broadside launch --pattern '*-service'     # Dirs ending in -service
```

### Limit Panes

Don't overwhelm your terminal:

```bash
broadside launch --max 4  # Only 4 panes instead of default 6
```

### Scripted Usage

Chain commands for automation:

```bash
broadside launch --model haiku --no-attach
broadside broadcast -y "Generate README"
broadside wait --timeout 300 --on-complete 'broadside aggregate --format summary -o report.md'
broadside capture -o ./output
broadside kill -y
```

Or use pipeline for simpler automation:

```bash
broadside pipeline \
  --prompt "Generate README" \
  --model haiku \
  --retries 3 \
  --on-complete 'notify "Workflow complete"'
```

### Output Formats

```bash
broadside aggregate --format summary  # Claude summarizes all outputs
broadside aggregate --format diff     # Show differences between outputs
broadside aggregate --format concat   # Simple concatenation
broadside report --format html        # HTML diff report with syntax highlighting
```

## Troubleshooting

### "Claude CLI not found"

Install from: https://claude.ai/download

Or use a different provider:

```bash
broadside launch --codex --model gpt-4.1
broadside launch --gemini --model gemini-1.5-pro
```

### "No broadside session active"

Run `broadside launch` first, or use `broadside resume` if you detached.

### Panes stuck as "busy"

Claude might be processing. Use `broadside monitor` for live view, or `broadside wait --timeout 60` with a timeout.

### Check what went wrong

View event log for debugging:

```bash
broadside events --tail 50
broadside events --type error
```

## Next Steps

- Explore `broadside <command> --help` for all options
- Create custom recipes for your common workflows
- Check the [README](README.md) for more examples
