# Parallel Feature Development with Broadside

This guide covers using broadside to implement multiple features in parallel using git worktrees and coordinated Claude agents.

## Overview

The parallel development workflow enables you to:

1. **Plan** - Triage features, identify conflicts, create GitHub issues
2. **Execute** - Spawn parallel agents in isolated worktrees
3. **Review** - Batch review PRs and merge

This is powered by:

- The `pr-issue-worktrees` recipe (spawns agents per issue)
- Two Claude skills for planning and review

## Prerequisites

### Install the worktree recipe

```bash
cp recipes/pr-issue-worktrees.yaml ~/.config/broadside/recipes/
```

### Verify gh CLI is authenticated

```bash
gh auth status
```

## Workflow

```
┌─────────────────────────────────────────────────────────────┐
│                     PLANNING PHASE                          │
│  /broadside-parallel-planner                                   │
│                                                             │
│  1. Read feature source (doc, issues, or user input)        │
│  2. Triage: impact, effort, file conflicts                  │
│  3. Group into parallel batches                             │
│  4. Create GitHub issues                                    │
│  5. Generate implementation plan                            │
└─────────────────────────────────────────────────────────────┘
                            │
                            ▼
┌─────────────────────────────────────────────────────────────┐
│                    EXECUTION PHASE                          │
│  broadside recipe run pr-issue-worktrees                       │
│                                                             │
│  1. Creates git worktrees per issue                         │
│  2. Spawns Claude agent per worktree                        │
│  3. Each agent implements one feature                       │
│  4. Agents create PRs when done                             │
└─────────────────────────────────────────────────────────────┘
                            │
                            ▼
┌─────────────────────────────────────────────────────────────┐
│                     REVIEW PHASE                            │
│  /broadside-pr-reviewer                                        │
│                                                             │
│  1. List PRs from broadside/* branches                         │
│  2. Review each: diff, CI status, acceptance criteria       │
│  3. Approve or request changes                              │
│  4. Merge in correct order                                  │
│  5. Cleanup worktrees                                       │
└─────────────────────────────────────────────────────────────┘
```

## Phase 1: Planning

### Option A: From a document

If you have a brainstorm, spec, or planning document:

```
Plan parallel implementation from @docs/ideas/my-features.md
```

### Option B: From open issues

If features are already in GitHub issues:

```
Set up broadside agents for our open issues
```

### Option C: From scratch

Describe features directly:

```
Plan parallel implementation for: JSON output, recipe builder, smart filtering
```

### What the planner does

1. **Triages features** into a table:

   | Feature        | Impact | Effort | Files              | Conflicts |
   | -------------- | ------ | ------ | ------------------ | --------- |
   | JSON Output    | 3      | 1      | `capture.sh`       | None      |
   | Recipe Builder | 5      | 2      | `recipe_create.sh` | None      |
   | Smart Filter   | 4      | 2      | `launch.sh`        | None      |

2. **Groups into batches** - features that touch different files can run in parallel

3. **Creates GitHub issues** with acceptance criteria

4. **Generates a plan** at `docs/plans/YYYY-MM-DD-<batch>.md`

5. **Outputs the command** to launch agents

## Phase 2: Execution

### Launch parallel agents

```bash
broadside recipe run pr-issue-worktrees --items "issue:5,issue:6,issue:7"
```

This will:

- Create worktrees in `.broadside-worktrees/run-YYYYMMDD-HHMMSS/`
- Spawn a tmux pane per worktree
- Start a Claude agent in each pane
- Each agent sees `.broadside-task` with their assigned issue

### Monitor progress

```bash
# Check status
broadside status

# Watch in real-time
broadside status --watch

# Wait for all to complete
broadside wait

# Attach to session
broadside attach
```

### What agents do

Each agent:

1. Reads `.broadside-task` to see assigned issue
2. Fetches full issue details (`gh issue view`)
3. Implements the feature
4. Runs quality checks (shellcheck, tests)
5. Creates a PR (`gh pr create`)

## Phase 3: Review

After agents complete (broadside wait returns):

```
Review the broadside PRs
```

### What the reviewer does

1. **Lists PRs** from `broadside/*` branches

2. **For each PR**, checks:
   - CI status
   - Diff summary
   - Acceptance criteria match
   - Code quality

3. **Provides verdict**:
   - Approved: ready to merge
   - Changes requested: with specific feedback

4. **Suggests merge order** based on file conflicts

### Merge approved PRs

```bash
# One at a time
gh pr merge <number> --squash --delete-branch

# Or batch (if no conflicts)
for pr in 8 9 10; do
  gh pr merge $pr --squash --delete-branch
done
```

### Post-merge verification

```bash
# Pull latest
git pull origin main

# Run quality gates
shellcheck **/*.sh

# Verify features work
broadside capture --json | jq .  # Test JSON output feature
```

### Cleanup

```bash
rm -rf .broadside-worktrees
git worktree prune
```

## Example: Full Workflow

```bash
# 1. PLAN
# Claude session:
> Plan parallel implementation from @docs/ideas/workflow-features.md

# Output: Issues #5, #6, #7 created
# Output: docs/plans/2026-01-15-batch1.md

# 2. EXECUTE
broadside recipe run pr-issue-worktrees --items "issue:5,issue:6,issue:7"

# Monitor
broadside status --watch

# Wait for completion
broadside wait

# 3. REVIEW
# Claude session:
> Review the broadside PRs

# Merge approved PRs
gh pr merge 8 --squash
gh pr merge 9 --squash
gh pr merge 10 --squash

# 4. CLEANUP
rm -rf .broadside-worktrees
git worktree prune
git pull origin main
```

## Tips

### Batch sizing

- **3-5 features** per batch is ideal
- More than 5 gets hard to review
- Less than 3 might not be worth the overhead

### Conflict avoidance

- Put features touching the same file in different batches
- Review the "Files Touched" column during planning
- When in doubt, run sequentially

### Agent prompts

The default prompt tells agents to:

- Read their `.broadside-task`
- Implement the feature
- Run checks
- Create a PR

You can customize by editing the recipe's `prompt` field.

### Model selection

Edit `~/.config/broadside/recipes/pr-issue-worktrees.yaml`:

```yaml
model: opus # or haiku, sonnet
```

Opus is recommended for complex features; Haiku for simple tasks.

## Troubleshooting

### Agents didn't receive prompt

Check that broadcast went to correct session:

```bash
cat ~/.config/broadside/current-session.json
```

Re-broadcast manually:

```bash
broadside broadcast --yes < prompt.txt
```

### Worktree creation failed

Check for existing branches:

```bash
git branch -a | grep broadside/
```

Clean up stale worktrees:

```bash
git worktree prune
```

### PR merge conflicts

If PRs conflict after merging others:

```bash
# Check mergeable status
gh pr view <number> --json mergeable

# Update branch
gh pr update <number> --rebase
```

## Related

- [pr-issue-worktrees recipe](../../recipes/pr-issue-worktrees.yaml)
- [Batch 1 example plan](../plans/completed/2026-01-15-batch1-parallel-features.md)
