# Batch 2: Observability Features

**Created:** 2026-01-15
**Status:** Ready after Batch 1 merges
**Source:** docs/ideas/2026-01-13-core-workflow-automation-brainstorm-gemini.md

---

## Overview

Two observability features that create new files with no conflicts. Can run in parallel after Batch 1 is merged.

| Issue                                                         | Feature                       | Files            | Effort |
| ------------------------------------------------------------- | ----------------------------- | ---------------- | ------ |
| [#12](https://github.com/dallascrilley/broadside/issues/12) | FEAT-002: TUI Dashboard       | new `monitor.sh` | Medium |
| [#13](https://github.com/dallascrilley/broadside/issues/13) | FEAT-006: Visual Diff Reports | new `report.sh`  | Medium |

---

## Prerequisites

**Batch 1 must be merged first:**

- [ ] #5 (JSON Output) merged
- [ ] #6 (Recipe Builder) merged
- [ ] #7 (Smart Filtering) merged

Both Batch 2 features create new command files, so they don't conflict with Batch 1 or each other.

---

## Coordinator Instructions

### Step 1: Verify Batch 1 Complete

```bash
# Check Batch 1 PRs are merged
gh pr list --state merged --search "FEAT-001 OR FEAT-003 OR FEAT-007"

# Pull latest
git pull origin main
```

### Step 2: Launch Parallel Agents

```bash
broadside recipe run pr-issue-worktrees --items "issue:12,issue:13"
```

### Step 3: Monitor Progress

```bash
broadside status --watch
broadside wait
```

### Step 4: Review PRs

```bash
gh pr list
gh pr view <number>
gh pr diff <number>
```

### Step 5: Merge

```bash
gh pr merge 14 --squash --delete-branch  # Adjust PR numbers
gh pr merge 15 --squash --delete-branch
```

### Step 6: Cleanup

```bash
rm -rf .broadside-worktrees
git worktree prune
git pull origin main
```

---

## Agent Instructions

Each agent receives a `.broadside-task` file with their assigned issue.

Agents should:

1. Read the issue fully (`gh issue view <n>`)
2. Create the new command file
3. Add routing in main `broadside` script
4. Run `shellcheck` on new files
5. Test the command manually
6. Create PR with `gh pr create`

---

## Future Batches

### Batch 3: NL Recipe Generator

| Feature  | Description                 | Depends On                  |
| -------- | --------------------------- | --------------------------- |
| FEAT-005 | Natural Language Recipe Gen | Batch 1 (recipe.sh changes) |

**Why separate:** Modifies `recipe.sh` which Batch 1 also touches.

### Batch 4: Self-Healing (Moonshot)

| Feature  | Description            | Notes                  |
| -------- | ---------------------- | ---------------------- |
| FEAT-004 | Self-Healing Workflows | Needs experiment first |

**Experiment needed:** Create a test script that greps output for errors and auto-retries. Success metric: >50% of simple errors fixed automatically.

---

## Success Criteria

Batch 2 is complete when:

- [ ] Both PRs merged to main
- [ ] `broadside monitor` displays live pane table
- [ ] `broadside report` generates HTML diff report
- [ ] No regressions in existing commands

---

## Verification Commands

```bash
# Test TUI Dashboard
broadside launch ~/test-projects --model haiku
broadside monitor  # Should show table view

# Test Visual Diff Reports
broadside broadcast "Add a comment to README.md"
broadside wait
broadside report  # Should open HTML in browser
```

---

## Rollback

If a feature causes issues:

```bash
git revert <commit-hash>
```

Each feature is in a separate file, so reverting one won't affect the other.
