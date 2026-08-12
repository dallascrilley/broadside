# broadside Feature Brainstorm

**Date:** 2026-01-31
**Focus:** General project improvements (DX, UX, performance, value-adds)

---

## Focus Summary

**Purpose:** broadside deploys Claude CLI (and other AI providers) across multiple directories simultaneously via tmux panes. It enables parallel AI-powered development workflows.

**Key flows:** Launch panes -> broadcast prompts -> wait for idle -> capture output -> aggregate results. Recipes and plans automate multi-step workflows.

**Constraints:** Bash-only CLI, depends on tmux + Claude CLI, session state in JSON, idle detection via prompt pattern matching.

**Risks/Unknowns:** Idle detection fragility with custom shells, no retry/recovery on failures, limited per-pane differentiation, no structured event system.

---

## Candidate Brainstorm (Unfiltered, max 20)

1. **Per-pane prompt dispatch** - Send different prompts to different panes in one command
2. **Retry/recovery system** - Auto-retry failed pane operations with backoff
3. **Quality gates script** - Add `./scripts/qa` with shellcheck + tests
4. **Structured event log** - Machine-parseable JSON event stream for all operations
5. **Prompt templates with variables** - `{{dir}}`, `{{branch}}`, `{{basename}}` interpolation in broadcast
6. **Pipeline command** - Chain launch->broadcast->wait->capture->aggregate in one invocation
7. **Dependency reduction** - Remove jq hard dependency; improve pure-bash JSON handling
8. **Tab completion** - Bash/zsh/fish completions for all commands and flags
9. **Session resume** - Re-attach to previous session without re-launching
10. **Webhook/callback on completion** - Notify external systems when all panes idle
11. **Content-based filtering** - Filter directories by file content (grep patterns) at launch
12. **Pane output streaming** - Real-time output aggregation instead of post-hoc capture
13. **Onboarding wizard** - Interactive first-run setup that validates deps and creates first recipe
14. **OpenTelemetry traces** - Trace span per pane lifecycle for observability
15. **Dry-run mode** - Preview what launch/broadcast/plan would do without executing
16. **Conditional broadcast** - Only send prompt to panes matching a filter (idle, specific dir pattern)
17. **Recipe marketplace** - Fetch community recipes from a GitHub repo
18. **Parallel plan execution** - Run plan tasks concurrently (not just sequential session creation)
19. **Git-aware auto-launch** - Auto-detect changed packages in monorepo and launch only for those
20. **Session snapshot/restore** - Serialize full session state (scrollback + metadata) for later replay

---

## Scoring

| # | Candidate | Impact | Effort | Expertise | Risk | Novelty | Priority (I/E) |
|--:|-----------|-------:|-------:|----------:|-----:|--------:|---------------:|
| 1 | Per-pane prompt dispatch | 5 | 3 | 2 | 2 | 3 | 1.67 |
| 2 | Retry/recovery | 3 | 3 | 2 | 2 | 2 | 1.0 |
| 3 | Quality gates script | 4 | 1 | 1 | 1 | 1 | 4.0 |
| 4 | Structured event log | 3 | 3 | 2 | 1 | 3 | 1.0 |
| 5 | Prompt templates | 5 | 2 | 1 | 1 | 3 | 2.5 |
| 6 | Pipeline command | 5 | 2 | 2 | 1 | 3 | 2.5 |
| 7 | Dependency reduction | 2 | 2 | 2 | 1 | 1 | 1.0 |
| 8 | Tab completion | 4 | 2 | 2 | 1 | 1 | 2.0 |
| 9 | Session resume | 3 | 2 | 2 | 2 | 2 | 1.5 |
| 10 | Webhook on completion | 3 | 2 | 2 | 1 | 3 | 1.5 |
| 11 | Content-based filtering | 3 | 2 | 2 | 1 | 2 | 1.5 |
| 12 | Pane output streaming | 4 | 4 | 3 | 3 | 4 | 1.0 |
| 13 | Onboarding wizard | 3 | 2 | 1 | 1 | 2 | 1.5 |
| 14 | OpenTelemetry traces | 2 | 4 | 4 | 2 | 4 | 0.5 |
| 15 | Dry-run mode | 4 | 2 | 1 | 1 | 2 | 2.0 |
| 16 | Conditional broadcast | 4 | 2 | 2 | 1 | 3 | 2.0 |
| 17 | Recipe marketplace | 3 | 3 | 2 | 2 | 4 | 1.0 |
| 18 | Parallel plan execution | 4 | 3 | 3 | 3 | 3 | 1.33 |
| 19 | Git-aware auto-launch | 5 | 2 | 2 | 2 | 4 | 2.5 |
| 20 | Session snapshot/restore | 3 | 4 | 3 | 3 | 4 | 0.75 |

---

## Top Improvements (Ranked)

| # | ID | Title | Cat. | Impact | Effort | Exp. | Risk | Novelty | Priority | Targets / Search |
|--:|---|---|---|---:|---:|---:|---:|---:|---:|---|
| 1 | IMP-001 | Add quality gates script (`./scripts/qa`) | Conventional | 4 | 1 | 1 | 1 | 1 | 4.0 | DX, testing, CI |
| 2 | IMP-002 | Add prompt templates with variable interpolation | Creative | 5 | 2 | 1 | 1 | 3 | 2.5 | broadcast, templates, `{{dir}}` |
| 3 | IMP-003 | Add pipeline command for chained workflows | Creative | 5 | 2 | 2 | 1 | 3 | 2.5 | pipeline, chain, workflow |
| 4 | IMP-004 | Git-aware auto-launch for changed packages | Moonshot | 5 | 2 | 2 | 2 | 4 | 2.5 | monorepo, git diff, auto-detect |
| 5 | IMP-005 | Add tab completion for bash/zsh/fish | Conventional | 4 | 2 | 2 | 1 | 1 | 2.0 | completion, DX, shell |
| 6 | IMP-006 | Add dry-run mode to all mutating commands | Conventional | 4 | 2 | 1 | 1 | 2 | 2.0 | dry-run, preview, safety |
| 7 | IMP-007 | Add conditional broadcast with pane filters | Creative | 4 | 2 | 2 | 1 | 3 | 2.0 | broadcast, filter, selective |
| 8 | IMP-008 | Per-pane prompt dispatch | Creative | 5 | 3 | 2 | 2 | 3 | 1.67 | dispatch, per-pane, multi-prompt |
| 9 | IMP-009 | Add structured JSON event log for observability | Conventional | 3 | 3 | 2 | 1 | 3 | 1.0 | observability, events, JSON log |

---

### IMP-001: Add quality gates script (`./scripts/qa`)

- **Kind:** improvement
- **Category:** Conventional
- **Type:** DX
- **Area:** build
- **Owner role:** Fullstack
- **Epic:** EPIC-01
- **Experiment category:** none

**Scope:** Create `./scripts/qa` that runs shellcheck on all `.sh` files and executes the test suite. Integrate with CI.

**Implementation steps:**
1. Create `./scripts/qa` that runs `shellcheck broadside lib/common.sh commands/*.sh`
2. Add test runner step that executes all `tests/*.test.sh`
3. Add exit code aggregation (fail if any gate fails)
4. Support `QA_STRICT=1` and `QA_FAIL_FAST=1` env vars
5. Add GitHub Actions workflow for CI

**Acceptance criteria:**
- [ ] `./scripts/qa` runs shellcheck + tests and reports pass/fail
- [ ] Exit code is non-zero if any check fails
- [ ] Works without external deps beyond shellcheck and bash
- [ ] CI workflow triggers on push and PR

**Test plan:**
- Unit: Verify exit codes for passing and failing scenarios
- Location: `tests/qa.test.sh`

---

### IMP-002: Add prompt templates with variable interpolation

- **Kind:** improvement
- **Category:** Creative
- **Type:** feature
- **Area:** backend
- **Owner role:** Fullstack
- **Epic:** EPIC-02
- **Experiment category:** creative

**Scope:** Allow `broadside broadcast` and recipe prompts to use `{{dir}}`, `{{basename}}`, `{{branch}}`, `{{index}}` variables that expand per-pane.

**Implementation steps:**
1. Add `expand_template()` function to `lib/common.sh`
2. Disable tmux sync temporarily; iterate panes; send per-pane expanded prompt
3. Support variables: `{{dir}}` (full path), `{{basename}}` (dir name), `{{branch}}` (git branch), `{{index}}` (pane number)
4. Add `--template` flag to `broadcast` to signal template mode
5. Update recipe runner to support templates in step prompts
6. Document template syntax in README

**Acceptance criteria:**
- [ ] `broadside broadcast --template "Fix tests in {{basename}}"` sends unique prompts per pane
- [ ] All 4 variables resolve correctly
- [ ] Non-template broadcasts still use sync mode (no regression)
- [ ] Recipe prompts support templates

**Test plan:**
- Unit: Template expansion with known variables
- Integration: Broadcast with `--template` flag sends different text per pane
- Location: `tests/template.test.sh`

**Small experiment:** Implement `expand_template()` + test with a 2-pane session.
**Success metric:** Each pane receives its own directory name in the prompt.
**Rollback plan:** Remove `--template` flag; broadcast remains sync-only.

---

### IMP-003: Add pipeline command for chained workflows

- **Kind:** improvement
- **Category:** Creative
- **Type:** feature
- **Area:** backend
- **Owner role:** Fullstack
- **Epic:** EPIC-02
- **Experiment category:** creative

**Scope:** New `broadside pipeline` command that chains: launch -> broadcast -> wait -> capture -> aggregate in a single invocation with a declarative spec.

**Implementation steps:**
1. Create `commands/pipeline.sh` with `cmd_pipeline()` and usage
2. Accept YAML or CLI flags defining steps: `--launch-args`, `--prompt`, `--aggregate-format`
3. Implement step sequencing: launch, broadcast prompt, wait for idle, capture, aggregate
4. Add `--on-error` flag (abort|continue|retry)
5. Emit structured JSON result at the end

**Acceptance criteria:**
- [ ] `broadside pipeline --dirs ./repos/* --prompt "Run tests" --aggregate summary` works end-to-end
- [ ] Each step logs progress to stderr
- [ ] Pipeline aborts on failure by default; `--on-error continue` overrides
- [ ] JSON result includes per-pane status and aggregate output

**Test plan:**
- Unit: Step sequencing logic
- Integration: Full pipeline with mocked tmux
- Location: `tests/pipeline.test.sh`

**Small experiment:** Implement minimal 3-step pipeline (launch, broadcast, wait) without aggregate.
**Success metric:** Single command replaces manual 3-command workflow.
**Rollback plan:** Remove `commands/pipeline.sh`; existing commands unaffected.

---

### IMP-004: Git-aware auto-launch for changed packages

- **Kind:** improvement
- **Category:** Moonshot
- **Type:** feature
- **Area:** backend
- **Owner role:** Fullstack
- **Epic:** EPIC-03
- **Experiment category:** moonshot

**Scope:** `broadside launch --changed` auto-detects which directories have uncommitted changes or differ from a base branch, and launches panes only for those.

**Implementation steps:**
1. Add `--changed [base]` flag to launch (default base: `main`)
2. Run `git diff --name-only $base...HEAD` to find changed files
3. Map changed files to their parent directories (configurable depth)
4. Intersect with target directory pattern
5. Launch panes only for matched directories
6. Support `--changed-uncommitted` variant using `git status`

**Acceptance criteria:**
- [ ] `broadside launch --changed` only spawns panes for dirs with changes
- [ ] Works with monorepo structures (maps files to package dirs)
- [ ] Falls back to normal launch if no changes detected (with warning)
- [ ] Combines with existing `--filter-*` flags

**Test plan:**
- Unit: File-to-directory mapping logic
- Integration: Launch with mocked git diff output
- Location: `tests/changed-launch.test.sh`

**Small experiment:** Implement `--changed-uncommitted` using `git status --porcelain`.
**Success metric:** Correctly identifies and launches only dirty directories.
**Rollback plan:** Remove `--changed` flag; launch behavior unchanged.

---

### IMP-005: Add tab completion for bash/zsh/fish

- **Kind:** improvement
- **Category:** Conventional
- **Type:** DX
- **Area:** build
- **Owner role:** Fullstack
- **Epic:** EPIC-01
- **Experiment category:** none

**Scope:** Generate shell completion scripts for all broadside commands, subcommands, and flags.

**Implementation steps:**
1. Create `completions/broadside.bash` with `_broadside()` completion function
2. Create `completions/broadside.zsh` with `_broadside` compdef
3. Create `completions/broadside.fish` with `complete` commands
4. Add `broadside completion <shell>` subcommand that prints the completion script
5. Update `install.sh` to optionally install completions
6. Document in README

**Acceptance criteria:**
- [ ] `broadside <TAB>` lists all subcommands
- [ ] `broadside launch --<TAB>` lists all launch flags
- [ ] `broadside recipe <TAB>` lists recipe subcommands
- [ ] Works in bash, zsh, and fish

**Test plan:**
- Unit: Verify completion output matches current command list
- Location: `tests/completion.test.sh`

---

### IMP-006: Add dry-run mode to all mutating commands

- **Kind:** improvement
- **Category:** Conventional
- **Type:** DX
- **Area:** backend
- **Owner role:** Fullstack
- **Epic:** EPIC-01
- **Experiment category:** none

**Scope:** Add `--dry-run` flag to launch, broadcast, kill, cleanup, and plan commands that shows what would happen without executing.

**Implementation steps:**
1. Add `BROADSIDE_DRY_RUN` global variable set by `--dry-run` flag in main `broadside` script
2. Add `is_dry_run()` helper to `lib/common.sh`
3. Wrap tmux session creation, key sends, and kills in dry-run guards
4. Print planned actions to stderr with `[DRY RUN]` prefix
5. Ensure plan runner respects dry-run (shows worktrees it would create)

**Acceptance criteria:**
- [ ] `broadside launch --dry-run ./repos/*` shows panes it would create without creating them
- [ ] `broadside broadcast --dry-run "hello"` shows what would be sent
- [ ] `broadside kill --dry-run` shows session it would terminate
- [ ] No tmux state is modified during dry-run

**Test plan:**
- Unit: Verify no tmux commands executed when dry-run is set
- Location: `tests/dry-run.test.sh`

---

### IMP-007: Add conditional broadcast with pane filters

- **Kind:** improvement
- **Category:** Creative
- **Type:** feature
- **Area:** backend
- **Owner role:** Fullstack
- **Epic:** EPIC-02
- **Experiment category:** creative

**Scope:** Allow `broadside broadcast` to target specific panes by status (idle/busy), directory pattern, or index.

**Implementation steps:**
1. Add `--only-idle` flag to broadcast (send only to idle panes)
2. Add `--only-dir <pattern>` flag to filter by directory glob
3. Add `--panes <1,3,5>` flag for explicit pane selection
4. Temporarily disable sync; iterate matching panes; send prompt individually
5. Re-enable sync after if it was on

**Acceptance criteria:**
- [ ] `broadside broadcast --only-idle "continue"` skips busy panes
- [ ] `broadside broadcast --only-dir "api*" "fix the tests"` targets only matching dirs
- [ ] `broadside broadcast --panes 1,3 "hello"` sends to specific panes only
- [ ] Sync mode restored after selective broadcast

**Test plan:**
- Unit: Pane filtering logic
- Integration: Selective broadcast with mocked pane states
- Location: `tests/conditional-broadcast.test.sh`

**Small experiment:** Implement `--only-idle` flag only.
**Success metric:** Busy panes are skipped; idle panes receive the prompt.
**Rollback plan:** Remove filter flags; broadcast stays sync-only.

---

### IMP-008: Per-pane prompt dispatch

- **Kind:** improvement
- **Category:** Creative
- **Type:** feature
- **Area:** backend
- **Owner role:** Fullstack
- **Epic:** EPIC-02
- **Experiment category:** creative

**Scope:** New `broadside dispatch` command that sends unique prompts to each pane from a file (one prompt per line or JSON mapping).

**Implementation steps:**
1. Create `commands/dispatch.sh` with `cmd_dispatch()` and usage
2. Accept `--file <prompts.txt>` (line N = pane N) or `--json <map.json>` (dir -> prompt)
3. Disable sync; iterate panes; send matching prompt
4. Support `--skip-unmatched` to leave unmapped panes alone
5. Log which pane received which prompt

**Acceptance criteria:**
- [ ] `broadside dispatch --file prompts.txt` sends line 1 to pane 1, line 2 to pane 2, etc.
- [ ] `broadside dispatch --json map.json` maps by directory path
- [ ] Error if prompt count doesn't match pane count (unless `--skip-unmatched`)
- [ ] Works with current session auto-detection

**Test plan:**
- Unit: Prompt-to-pane mapping logic
- Integration: Dispatch with mocked panes
- Location: `tests/dispatch.test.sh`

**Small experiment:** Implement file-based dispatch (line-per-pane) only.
**Success metric:** 3 panes each receive their unique prompt from a 3-line file.
**Rollback plan:** Remove `commands/dispatch.sh`; no impact on existing commands.

---

### IMP-009: Add structured JSON event log for observability

- **Kind:** improvement
- **Category:** Conventional
- **Type:** observability
- **Area:** backend
- **Owner role:** Fullstack
- **Epic:** EPIC-03
- **Experiment category:** none

**Scope:** Emit structured JSON events (one per line) to `~/.config/broadside/events.jsonl` for all significant operations.

**Implementation steps:**
1. Add `emit_event()` function to `lib/common.sh` that appends JSONL to events file
2. Define event types: `session.created`, `session.killed`, `broadcast.sent`, `pane.idle`, `pane.exited`, `capture.completed`, `aggregate.completed`
3. Include timestamp, session name, event type, and event-specific data
4. Add `broadside events` subcommand to tail/query the log
5. Add `--events-off` global flag to disable
6. Add log rotation (max 10MB, keep last 3)

**Acceptance criteria:**
- [ ] All major operations emit JSONL events
- [ ] `broadside events --tail 20` shows recent events
- [ ] `broadside events --type broadcast.sent` filters by type
- [ ] Events file doesn't grow unbounded (rotation works)

**Test plan:**
- Unit: Event emission and JSON structure
- Integration: Full workflow produces expected event sequence
- Location: `tests/events.test.sh`

---

## Epics

### EPIC-01: Developer Experience & CI
**Children:** IMP-001, IMP-005, IMP-006

Foundational DX improvements: quality gates, shell completion, and dry-run safety net. These are low-risk, high-value improvements that make the tool more professional and maintainable.

### EPIC-02: Smart Prompt Delivery
**Children:** IMP-002, IMP-003, IMP-007, IMP-008

The core value proposition of broadside is sending work to multiple agents. This epic makes prompt delivery flexible: templates, pipelines, conditional targeting, and per-pane dispatch transform broadcast from "same message everywhere" to "right message to right pane."

### EPIC-03: Intelligence & Observability
**Children:** IMP-004, IMP-009

Make the tool smarter (auto-detect what to launch) and more observable (structured event log). These features move broadside from manual orchestration toward intelligent automation.

---

## Rationale for #1

`IMP-001` (quality gates script) is the highest priority because it has the best impact-to-effort ratio (4.0) with zero risk. It's a 30-line bash script that immediately enables CI, prevents regressions, and unblocks every other improvement. Every subsequent change benefits from having `./scripts/qa` in place. It also closes an explicit backlog item.

---

## Notes / Assumptions

- All improvements are scoped to bash; no language changes.
- Provider support (Claude/Codex/Gemini/OpenCode) is assumed stable; improvements build on top.
- jq remains optional; all JSON features degrade gracefully without it.
- Template variable syntax `{{var}}` chosen to avoid conflict with bash `$var` expansion.
- Pipeline command (IMP-003) could subsume recipe runner long-term but is designed as complementary.
