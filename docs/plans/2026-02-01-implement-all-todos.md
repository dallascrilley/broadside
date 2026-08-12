# Implement All TODOs — Parallel Plan

**Created:** 2026-02-01
**Status:** Ready to Execute
**Source:** `TODOS.md`

---

## Overview

5 features from TODOS.md, split into 2 batches based on file-conflict analysis. Batch 1 has zero file overlap and runs fully parallel. Batch 2 features share `lib/common.sh` and `commands/pipeline.sh` with each other but not with Batch 1.

---

## Batch 1: Parallel (no file conflicts)

| Issue | Feature | Files | Effort |
|-------|---------|-------|--------|
| [#20](https://github.com/dallascrilley/broadside/issues/20) | Test coverage for new commands | `tests/` (new files) | M |
| [#21](https://github.com/dallascrilley/broadside/issues/21) | Session resume | `commands/resume.sh` (new), `lib/common.sh`, `launch.sh`, `broadside` | S |
| [#22](https://github.com/dallascrilley/broadside/issues/22) | Reduce jq dependency | `lib/common.sh`, `aggregate.sh`, `capture.sh`, `events.sh`, `pipeline.sh` | M |

**Why parallel-safe:** Tests touch only `tests/`. Resume adds a new command file and touches `launch.sh`/`broadside` (untouched by jq reduction). Jq reduction touches `aggregate`/`capture`/`events`/`pipeline` (untouched by resume). The `lib/common.sh` overlap between resume and jq is low-risk: resume adds session detection helpers while jq adds JSON parsing helpers — different sections, additive only.

### Coordinator Instructions

#### Step 1: Launch Parallel Agents

```bash
broadside recipe run pr-issue-worktrees --items "issue:20,issue:21,issue:22"
```

#### Step 2: Monitor Progress

```bash
broadside status --watch
broadside wait
```

#### Step 3: Review Each PR

```bash
gh pr list
gh pr view <number>
gh pr diff <number>
```

#### Step 4: Merge (order matters for common.sh)

```bash
# Merge tests first (zero conflict risk)
gh pr merge <#20-pr> --squash

# Then resume (small common.sh changes)
gh pr merge <#21-pr> --squash

# Then jq reduction (larger common.sh changes)
gh pr merge <#22-pr> --squash
```

#### Step 5: Cleanup

```bash
broadside cleanup
```

---

## Batch 2: Sequential after Batch 1 merges

| Issue | Feature | Files | Effort | Depends On |
|-------|---------|-------|--------|------------|
| [#23](https://github.com/dallascrilley/broadside/issues/23) | Retry/recovery | `lib/common.sh`, `broadcast.sh`, `capture.sh`, `pipeline.sh`, `events.sh` | M | #22 (jq reduction) |
| [#24](https://github.com/dallascrilley/broadside/issues/24) | Completion callback | `wait.sh`, `pipeline.sh`, `lib/common.sh`, `broadside` | S | #23 (retry) |

**Why sequential:** Both touch `pipeline.sh` and `lib/common.sh`. Retry must land before callback so the callback fires after retries exhaust (not before). Callback also touches `broadside` flag parsing which is simpler to merge after retry is stable.

### Coordinator Instructions

```bash
# After Batch 1 is merged and main is clean:
broadside recipe run pr-issue-worktrees --items "issue:23,issue:24"
```

Merge order: #23 (retry) first, then #24 (callback).

---

## Agent Instructions

Each agent receives a `.broadside-task` file with the issue number. Agents should:

1. Read the issue fully: `gh issue view <n>`
2. Create feature branch: `feat/<short-name>`
3. Implement per acceptance criteria in the issue
4. Run `./scripts/qa` — must pass
5. Create PR: `gh pr create --title "<title>" --body "Closes #<n>"`
6. Summarize what was done

---

## Success Criteria

- [ ] All 5 PRs merged to main
- [ ] `./scripts/qa` passes after all merges
- [ ] `broadside resume` works end-to-end
- [ ] All commands function without jq installed
- [ ] `broadside broadcast --retries 3` retries on failure
- [ ] `broadside wait --on-complete "echo done"` fires callback
- [ ] Test count increases from 18 to 24+
