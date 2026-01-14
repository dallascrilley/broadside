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

## Common Workflows

### README Generation

```bash
cd ~/projects
wizard launch --model haiku
wizard broadcast "Check if README.md exists. If not, create one with project name, description, install instructions, and usage."
wizard wait --timeout 300
wizard capture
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
wizard wait --timeout 300
wizard capture -o ./output
wizard aggregate --format summary -o report.md
wizard kill -y
```

### Output Formats

```bash
wizard aggregate --format summary  # Claude summarizes all outputs
wizard aggregate --format diff     # Show differences between outputs
wizard aggregate --format concat   # Simple concatenation
```

## Troubleshooting

### "Claude CLI not found"

Install from: https://claude.ai/download

### "No wizard session active"

Run `wizard launch` first before using other commands.

### Panes stuck as "busy"

Claude might be processing. Use `wizard status --watch` to monitor, or `wizard wait --timeout 60` with a timeout.

### tmux key bindings

While attached to a wizard session:

- `Ctrl-b d` — Detach (session keeps running)
- `Ctrl-b :setw synchronize-panes off` — Disable sync to type in one pane
- `Ctrl-b :setw synchronize-panes on` — Re-enable sync

## Next Steps

- Explore `wizard <command> --help` for all options
- Create custom recipes for your common workflows
- Check the [README](README.md) for more examples
