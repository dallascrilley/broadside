# Batch 1: Parallel Feature Implementation Plan

**Created:** 2026-01-15
**Status:** Ready to Execute
**Source:** docs/ideas/2026-01-13-core-workflow-automation-brainstorm-gemini.md

---

## Overview

Three features from the core workflow automation brainstorm, selected for parallel implementation because they have **no file conflicts** and can be merged independently.

| Issue                                                       | Feature                   | Files                        | Effort  |
| ----------------------------------------------------------- | ------------------------- | ---------------------------- | ------- |
| [#5](https://github.com/dallascrilley/broadside/issues/5) | FEAT-007: JSON Output     | `capture.sh`, `aggregate.sh` | Low     |
| [#6](https://github.com/dallascrilley/broadside/issues/6) | FEAT-001: Recipe Builder  | new `recipe_create.sh`       | Low-Med |
| [#7](https://github.com/dallascrilley/broadside/issues/7) | FEAT-003: Smart Filtering | `launch.sh`, `common.sh`     | Low-Med |

---

## Coordinator Instructions

### Step 1: Launch Parallel Agents

From the broadside repo root:

```bash
broadside recipe run pr-issue-worktrees --items "issue:5,issue:6,issue:7"
```

> **Note:** Recipe must be in `~/.config/broadside/recipes/`. Copy built-in:
> `cp recipes/pr-issue-worktrees.yaml ~/.config/broadside/recipes/`

This will:

1. Create three git worktrees in `.broadside-worktrees/`
2. Spawn three tmux panes, one per issue
3. Each agent sees its `.broadside-task` file with the assigned issue

### Step 2: Monitor Progress

```bash
# Attach to the broadside session
broadside attach

# Or check status without attaching
broadside status

# Wait for all agents to finish
broadside wait
```

### Step 3: Review Each PR

Each agent should create a branch and push. Review individually:

```bash
# List PRs
gh pr list

# Review each PR
gh pr view <number>
gh pr diff <number>
```

### Step 4: Merge (No Conflicts Expected)

Since files don't overlap, merge in any order:

```bash
gh pr merge <number> --squash
```

### Step 5: Cleanup Worktrees

```bash
# Remove worktrees after merging
rm -rf .broadside-worktrees
git worktree prune
```

---

## Agent Instructions (Auto-loaded via .broadside-task)

Each agent receives:

- Issue number and title
- Link to full issue details
- Instruction to work only in their worktree

Agents should:

1. Read the issue fully (`gh issue view <n>`)
2. Implement per acceptance criteria
3. Run `shellcheck` on modified scripts
4. Create PR with `gh pr create`
5. Summarize what was done

---

## Batch 2 (After Batch 1 Merges)

| Feature  | Description         | Depends On                  |
| -------- | ------------------- | --------------------------- |
| FEAT-005 | NL Recipe Generator | FEAT-001 (recipe structure) |
| FEAT-006 | Visual Diff Reports | None                        |
| FEAT-002 | TUI Dashboard       | None                        |

## Batch 3 (Experimental)

| Feature  | Description            | Notes                                                      |
| -------- | ---------------------- | ---------------------------------------------------------- |
| FEAT-004 | Self-Healing Workflows | Needs small experiment first - grep for errors, auto-retry |

---

## Success Criteria

Batch 1 is complete when:

- [ ] All three PRs merged to main
- [ ] `broadside capture --json | jq .` works
- [ ] `broadside recipe create` walks through interactive prompts
- [ ] `broadside launch --filter-has-file package.json` filters correctly
- [ ] No regressions in existing commands

---

## Rollback

If a feature causes issues after merge:

```bash
git revert <commit-hash>
```

Each feature is isolated, so reverting one won't affect others.
