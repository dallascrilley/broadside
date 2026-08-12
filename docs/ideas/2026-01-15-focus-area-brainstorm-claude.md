# Feature Brainstorm: 10x Development Capabilities

**Date:** 2026-01-15
**Focus:** Additional features and improvements to 10x development, building on the worktree feature

---

## Focus Summary

**Purpose:**
broadside has evolved from a simple "broadcast to panes" tool into a parallel AI orchestration platform. The recently added worktree feature (`pr-issue-worktrees` recipe) demonstrates its potential: spawn isolated git worktrees per PR/issue, each with a dedicated Claude instance, enabling true parallel development. This brainstorm focuses on features that amplify this 10x developer paradigm—reducing friction, improving coordination, and enabling more sophisticated agentic workflows.

**Key Flows:**

1. **Task Distribution:** Automatically divide work across agents (files, tests, components)
2. **Context Propagation:** Share discoveries between agents (one finds a pattern, others learn)
3. **Result Synthesis:** Merge parallel outputs into coherent deliverables
4. **Feedback Loops:** Agents review each other's work or iterate based on outcomes

**Constraints:**

- Must work with bash/tmux primitives (no node runtime required)
- Must support Claude CLI as primary provider
- Must preserve the "recipe" abstraction for repeatability
- Should degrade gracefully when gh CLI unavailable

**Risks/Unknowns:**

- LLM output parsing is non-deterministic
- tmux buffer capture has line limits
- Cross-agent communication needs careful design to avoid loops

---

## Candidate Brainstorm (Unfiltered)

1. **Agent-to-Agent Messaging** - Shared message bus for cross-pane communication
2. **Checkpoint/Resume Sessions** - Save broadside session state, resume after reboot
3. **Codebase Splitter** - Automatically partition files across N agents by module
4. **Consensus Voting** - Multiple agents propose solutions, majority wins
5. **Context Injection API** - Push context (files, decisions) to specific panes
6. **Dependency-Aware Launch** - Order pane startup based on package dependencies
7. **Error Escalation** - Auto-promote failures to human with full context
8. **File Lock Coordination** - Prevent multiple agents editing same file
9. **Git Conflict Auto-Resolution** - Detect and merge conflicts between worktrees
10. **Hot-Swap Recipes** - Change running prompt/model without killing session
11. **Incremental Progress API** - Structured output format for progress tracking
12. **Intelligent Routing** - Route tasks to agents based on expertise/history
13. **MCP Server Integration** - Expose broadside commands as MCP tools
14. **Multi-Stage Pipelines** - Chain recipes: stage1 outputs feed stage2 inputs
15. **Observability Metrics** - Token usage, time-to-idle, success rates per recipe
16. **Parallel Test Runner** - Split test suite across agents, aggregate results
17. **PR Chain Automation** - Create dependent PRs in correct merge order
18. **Recipe Composition** - Combine recipes: `readme-check + dep-audit` as one
19. **Semantic File Grouping** - Group related files for single-agent changes
20. **Template Variables** - `{{GIT_BRANCH}}`, `{{TIMESTAMP}}` in prompts

---

## Scores (All Candidates)

| ID   | Title                        | Impact | Effort | Exp. | Risk | Novelty | Priority |
| ---- | ---------------------------- | -----: | -----: | ---: | ---: | ------: | -------: |
| C-01 | Agent-to-Agent Messaging     |      5 |      4 |    4 |    4 |       5 |     1.25 |
| C-02 | Checkpoint/Resume Sessions   |      4 |      3 |    2 |    2 |       2 |     1.33 |
| C-03 | Codebase Splitter            |      5 |      3 |    3 |    3 |       4 |     1.67 |
| C-04 | Consensus Voting             |      4 |      4 |    4 |    4 |       5 |     1.00 |
| C-05 | Context Injection API        |      4 |      2 |    2 |    2 |       3 |     2.00 |
| C-06 | Dependency-Aware Launch      |      3 |      2 |    2 |    2 |       2 |     1.50 |
| C-07 | Error Escalation             |      4 |      2 |    2 |    2 |       3 |     2.00 |
| C-08 | File Lock Coordination       |      4 |      3 |    3 |    2 |       3 |     1.33 |
| C-09 | Git Conflict Auto-Resolution |      4 |      4 |    4 |    4 |       4 |     1.00 |
| C-10 | Hot-Swap Recipes             |      3 |      2 |    2 |    2 |       3 |     1.50 |
| C-11 | Incremental Progress API     |      4 |      2 |    2 |    2 |       3 |     2.00 |
| C-12 | Intelligent Routing          |      4 |      4 |    4 |    4 |       4 |     1.00 |
| C-13 | MCP Server Integration       |      5 |      3 |    3 |    2 |       4 |     1.67 |
| C-14 | Multi-Stage Pipelines        |      5 |      3 |    3 |    3 |       4 |     1.67 |
| C-15 | Observability Metrics        |      4 |      2 |    2 |    1 |       2 |     2.00 |
| C-16 | Parallel Test Runner         |      5 |      2 |    2 |    2 |       3 |     2.50 |
| C-17 | PR Chain Automation          |      4 |      3 |    3 |    3 |       4 |     1.33 |
| C-18 | Recipe Composition           |      4 |      2 |    2 |    2 |       3 |     2.00 |
| C-19 | Semantic File Grouping       |      4 |      3 |    3 |    3 |       4 |     1.33 |
| C-20 | Template Variables           |      3 |      1 |    1 |    1 |       2 |     3.00 |

---

## Top Improvements (Ranked)

|   # | ID      | Title                    | Cat.         | Impact | Effort | Exp. | Risk | Novelty | Priority | Targets / Search                            |
| --: | ------- | ------------------------ | ------------ | -----: | -----: | ---: | ---: | ------: | -------: | ------------------------------------------- |
|   1 | IMP-001 | Parallel Test Runner     | Conventional |      5 |      2 |    2 |    2 |       3 |     2.50 | `broadside test`, `split`, `aggregate`         |
|   2 | IMP-002 | Template Variables       | Conventional |      3 |      1 |    1 |    1 |       2 |     3.00 | `{{BRANCH}}`, `prompt`, `interpolation`     |
|   3 | IMP-003 | Observability Metrics    | Conventional |      4 |      2 |    2 |    1 |       2 |     2.00 | `metrics`, `token`, `success-rate`          |
|   4 | IMP-004 | Context Injection API    | Conventional |      4 |      2 |    2 |    2 |       3 |     2.00 | `broadside inject`, `context`, `pane`          |
|   5 | IMP-005 | Error Escalation         | Conventional |      4 |      2 |    2 |    2 |       3 |     2.00 | `escalate`, `failure`, `notify`             |
|   6 | IMP-006 | Recipe Composition       | Conventional |      4 |      2 |    2 |    2 |       3 |     2.00 | `compose`, `chain`, `sequence`              |
|   7 | IMP-007 | Multi-Stage Pipelines    | Creative     |      5 |      3 |    3 |    3 |       4 |     1.67 | `pipeline`, `stage`, `output-input`         |
|   8 | IMP-008 | Codebase Splitter        | Creative     |      5 |      3 |    3 |    3 |       4 |     1.67 | `split`, `partition`, `semantic`            |
|   9 | IMP-009 | MCP Server Integration   | Creative     |      5 |      3 |    3 |    2 |       4 |     1.67 | `mcp`, `tool`, `integration`                |
|  10 | IMP-010 | Agent-to-Agent Messaging | Moonshot     |      5 |      4 |    4 |    4 |       5 |     1.25 | `message-bus`, `cross-pane`, `coordination` |

**Category validation:** 3 Creative (IMP-007, IMP-008, IMP-009), 1 Moonshot (IMP-010), 1 Observability (IMP-003)

---

## Epics

### EPIC-01: Workflow Automation & Composition

**Child Improvements:** IMP-002, IMP-006, IMP-007
**Theme:** Chain recipes together and add dynamic prompt capabilities

### EPIC-02: Test & Quality Parallelization

**Child Improvements:** IMP-001, IMP-003
**Theme:** Run tests across agents and measure outcomes

### EPIC-03: Agent Coordination

**Child Improvements:** IMP-004, IMP-005, IMP-010
**Theme:** Enable agents to share context and escalate issues

### EPIC-04: External Integration

**Child Improvements:** IMP-008, IMP-009
**Theme:** Connect broadside to broader tooling ecosystem

---

## Detailed Improvements

### IMP-001: Parallel Test Runner

**ID:** IMP-001
**Kind:** improvement
**Category:** Conventional
**Type:** feature
**Area:** backend
**Owner Role:** Fullstack
**Parent Epic:** EPIC-02

**Scores:**

- Impact: 5
- Effort: 2
- Expertise: 2
- Risk: 2
- Novelty: 3
- Priority Score: 2.50

**Scope:**
New `broadside test` command that splits a test suite across N agents. Each agent runs a subset of tests, results are captured and aggregated. Supports common test runners (pytest, jest, go test).

**Implementation Steps:**

1. Create `commands/test.sh` with `--runner` flag (jest/pytest/go)
2. Implement test discovery: `jest --listTests`, `pytest --collect-only`, `go test -list .`
3. Partition test list into N chunks (one per agent/pane)
4. Launch broadside session with each pane receiving its test subset as env var
5. Auto-broadcast: `<runner> <subset>` to each pane
6. Implement `broadside test aggregate` to combine JUnit/JSON outputs
7. Exit with overall pass/fail status

**Acceptance Criteria:**

- [ ] `broadside test --runner jest` discovers and partitions tests
- [ ] Each pane runs only its assigned tests
- [ ] `broadside test aggregate` shows combined pass/fail count
- [ ] Exit code reflects overall suite status
- [ ] Works with `--max` to limit parallelism

**Test Plan:**

- Level: Integration
- Location: `tests/test_parallel.test.sh`
- Scenarios: jest with 10 tests across 3 panes, pytest with fixtures, single test edge case

**Targets / Search:** `broadside test`, `split`, `aggregate`, `jest`, `pytest`

**Experiment Category:** none

---

### IMP-002: Template Variables

**ID:** IMP-002
**Kind:** improvement
**Category:** Conventional
**Type:** DX
**Area:** backend
**Owner Role:** Fullstack
**Parent Epic:** EPIC-01

**Scores:**

- Impact: 3
- Effort: 1
- Expertise: 1
- Risk: 1
- Novelty: 2
- Priority Score: 3.00

**Scope:**
Support variable interpolation in recipe prompts: `{{GIT_BRANCH}}`, `{{DATE}}`, `{{REPO_NAME}}`, `{{PANE_INDEX}}`.

**Implementation Steps:**

1. Define variable list in `lib/common.sh`: `expand_template_vars()`
2. Gather values: `git branch --show-current`, `date +%Y-%m-%d`, etc.
3. In `recipe_run()`, pipe prompt through `sed` replacements
4. Support per-pane variables: `{{PANE_DIR}}`, `{{PANE_INDEX}}`
5. Document available variables in recipe help text

**Acceptance Criteria:**

- [ ] `{{GIT_BRANCH}}` in prompt expands to current branch
- [ ] `{{DATE}}` expands to YYYY-MM-DD format
- [ ] `{{PANE_INDEX}}` gives 0, 1, 2... per pane
- [ ] Unknown `{{VAR}}` passes through unchanged (no error)

**Test Plan:**

- Level: Unit
- Location: `tests/template_vars.test.sh`
- Scenarios: Branch substitution, date format, unknown variable passthrough

**Targets / Search:** `{{BRANCH}}`, `prompt`, `interpolation`, `template`

**Experiment Category:** none

---

### IMP-003: Observability Metrics

**ID:** IMP-003
**Kind:** improvement
**Category:** Conventional
**Type:** observability
**Area:** backend
**Owner Role:** Fullstack
**Parent Epic:** EPIC-02

**Scores:**

- Impact: 4
- Effort: 2
- Expertise: 2
- Risk: 1
- Novelty: 2
- Priority Score: 2.00

**Scope:**
Track and report broadside session metrics: time-to-idle per pane, total runtime, success/failure counts per recipe.

**Implementation Steps:**

1. Add `metrics.json` file in `~/.config/broadside/`
2. Record session start time in `launch.sh`
3. In `wait.sh`, record individual pane completion times
4. In `capture.sh`, detect success/failure patterns and increment counters
5. Create `broadside metrics` command to display/export stats
6. Add `--metrics` flag to `recipe run` for inline reporting

**Acceptance Criteria:**

- [ ] `broadside metrics` shows last 10 recipe runs with durations
- [ ] Per-pane time-to-idle is tracked
- [ ] Success/failure classification based on output keywords
- [ ] Metrics exportable as JSON for external dashboards

**Test Plan:**

- Level: Integration
- Location: `tests/metrics.test.sh`
- Scenarios: Record timing, query history, JSON export validation

**Targets / Search:** `metrics`, `token`, `success-rate`, `duration`, `observability`

**Experiment Category:** none

---

### IMP-004: Context Injection API

**ID:** IMP-004
**Kind:** improvement
**Category:** Conventional
**Type:** feature
**Area:** backend
**Owner Role:** Fullstack
**Parent Epic:** EPIC-03

**Scores:**

- Impact: 4
- Effort: 2
- Expertise: 2
- Risk: 2
- Novelty: 3
- Priority Score: 2.00

**Scope:**
Send files or text snippets to specific panes mid-session. Enables coordinator to share discoveries: "Pane 2 found an important pattern—inject it to panes 3-5."

**Implementation Steps:**

1. Create `broadside inject` command with `--pane <id>` and `--file <path>` / `--text <string>`
2. If file: read and format as "Context from coordinator: <content>"
3. Use `tmux send-keys` to inject to specific pane (disable sync temporarily)
4. Add `--all` flag to broadcast context to all panes
5. Support stdin: `cat findings.txt | broadside inject --pane 2`

**Acceptance Criteria:**

- [ ] `broadside inject --pane 2 --file context.md` sends file contents
- [ ] `broadside inject --all --text "Use pattern X"` broadcasts to all
- [ ] Injection prefixed with clear marker for agent to recognize
- [ ] Works mid-session without disrupting current agent work

**Test Plan:**

- Level: Integration
- Location: `tests/inject.test.sh`
- Scenarios: Single pane injection, broadcast mode, file vs text

**Targets / Search:** `broadside inject`, `context`, `pane`, `share`, `discovery`

**Experiment Category:** none

---

### IMP-005: Error Escalation

**ID:** IMP-005
**Kind:** improvement
**Category:** Conventional
**Type:** feature
**Area:** backend
**Owner Role:** Fullstack
**Parent Epic:** EPIC-03

**Scores:**

- Impact: 4
- Effort: 2
- Expertise: 2
- Risk: 2
- Novelty: 3
- Priority Score: 2.00

**Scope:**
Auto-detect when an agent hits a blocking error and surface it to human with full context. Terminal notification + optional desktop notification.

**Implementation Steps:**

1. Define error patterns in recipe config: `error_patterns: ["Error:", "FAILED", "panic:"]`
2. In `wait.sh` loop, check capture buffer against patterns
3. If matched, extract surrounding lines as context
4. Write to `~/.config/broadside/escalations/<timestamp>.md`
5. Print colored alert to terminal (even when waiting)
6. Optional: `terminal-notifier` or `notify-send` for desktop alert
7. Add `broadside escalations` command to list/view escalated issues

**Acceptance Criteria:**

- [ ] Errors matching patterns trigger immediate alert
- [ ] Escalation file contains pane ID, directory, and error context
- [ ] Alert visible in terminal during `broadside wait`
- [ ] `broadside escalations` lists recent escalations with summaries

**Test Plan:**

- Level: Integration
- Location: `tests/escalation.test.sh`
- Scenarios: Error pattern match, escalation file creation, list command

**Targets / Search:** `escalate`, `failure`, `notify`, `error`, `alert`

**Experiment Category:** none

---

### IMP-006: Recipe Composition

**ID:** IMP-006
**Kind:** improvement
**Category:** Conventional
**Type:** feature
**Area:** backend
**Owner Role:** Fullstack
**Parent Epic:** EPIC-01

**Scores:**

- Impact: 4
- Effort: 2
- Expertise: 2
- Risk: 2
- Novelty: 3
- Priority Score: 2.00

**Scope:**
Combine multiple recipes into a sequence: `broadside recipe compose "readme-check" "dep-audit"`. Run one after the other, with `wait` between stages.

**Implementation Steps:**

1. Add `broadside recipe compose <name1> <name2> ...` subcommand
2. Validate all named recipes exist
3. Run first recipe (launch + broadcast + wait)
4. On completion, run next recipe in same session (re-broadcast)
5. Support `--new-session` to kill between stages
6. Create composed recipe as new YAML with `stages:` array

**Acceptance Criteria:**

- [ ] `broadside recipe compose a b` runs a then b sequentially
- [ ] `broadside wait` called between stages automatically
- [ ] Composed recipe can be saved as new named recipe
- [ ] Error in stage N stops pipeline (configurable)

**Test Plan:**

- Level: Integration
- Location: `tests/compose.test.sh`
- Scenarios: Two-stage composition, mid-pipeline failure, save composed

**Targets / Search:** `compose`, `chain`, `sequence`, `multi-recipe`

**Experiment Category:** none

---

### IMP-007: Multi-Stage Pipelines

**ID:** IMP-007
**Kind:** improvement
**Category:** Creative
**Type:** feature
**Area:** backend
**Owner Role:** Fullstack
**Parent Epic:** EPIC-01

**Scores:**

- Impact: 5
- Effort: 3
- Expertise: 3
- Risk: 3
- Novelty: 4
- Priority Score: 1.67

**Scope:**
Define pipelines where output from stage N becomes input to stage N+1. Example: Stage 1 agents find TODOs → Stage 2 agents fix them.

**Implementation Steps:**

1. Add `pipeline` section to recipe schema: `stages: [{name, prompt, output_file}]`
2. After each stage completes, run `broadside capture --json` to collect outputs
3. Parse outputs and create input files for next stage
4. Support `{{PREV_OUTPUT}}` template variable for previous stage results
5. Pipeline status dashboard: `broadside pipeline status`
6. Allow stages to filter which panes continue (e.g., only panes with errors)
7. Final aggregation across all stages

**Acceptance Criteria:**

- [ ] Recipe with `stages:` array executes sequentially
- [ ] `{{PREV_OUTPUT}}` contains previous stage's captured output
- [ ] Failed panes can be filtered out or retried between stages
- [ ] `broadside pipeline status` shows stage-by-stage progress

**Test Plan:**

- Level: Integration
- Location: `tests/pipeline.test.sh`
- Scenarios: Two-stage pipeline, output propagation, pane filtering

**Targets / Search:** `pipeline`, `stage`, `output-input`, `chained`

**Experiment:**

- Category: creative
- Small Experiment (1-2 hours): Manually script a two-stage workflow using existing commands
- Success Metric: Stage 2 correctly receives Stage 1 outputs in 80% of test runs
- Rollback Plan: Remove `stages:` parsing, fall back to single-prompt recipes

---

### IMP-008: Codebase Splitter

**ID:** IMP-008
**Kind:** improvement
**Category:** Creative
**Type:** feature
**Area:** backend
**Owner Role:** Fullstack
**Parent Epic:** EPIC-04

**Scores:**

- Impact: 5
- Effort: 3
- Expertise: 3
- Risk: 3
- Novelty: 4
- Priority Score: 1.67

**Scope:**
Automatically partition a single codebase into N segments for parallel agent work. Strategy options: by directory, by file type, by dependency graph.

**Implementation Steps:**

1. Create `broadside split` command with `--strategy` flag
2. Strategy `dirs`: Group files by top-level directory
3. Strategy `types`: Group by extension (.ts, .py, .md)
4. Strategy `deps`: Parse imports, group connected files (needs AST or simple regex)
5. Output: List of file groups, each assigned to a pane
6. Generate `.broadside-context` file per group listing assigned files
7. Launch panes where each agent's prompt includes "Focus on: <file-list>"

**Acceptance Criteria:**

- [ ] `broadside split --strategy dirs` partitions by directory
- [ ] `broadside split --strategy types` groups by file extension
- [ ] Each pane receives its file list in `.broadside-context`
- [ ] Agent prompt automatically references the context file

**Test Plan:**

- Level: Integration
- Location: `tests/split.test.sh`
- Scenarios: Monorepo with packages/, file-type grouping, empty directory edge case

**Targets / Search:** `split`, `partition`, `semantic`, `files`, `codebase`

**Experiment:**

- Category: creative
- Small Experiment (1-2 hours): Manually group files by extension and test with 2 agents
- Success Metric: Agents stay within their assigned file boundaries in 90% of turns
- Rollback Plan: Remove command, document manual workaround in recipes

---

### IMP-009: MCP Server Integration

**ID:** IMP-009
**Kind:** improvement
**Category:** Creative
**Type:** feature
**Area:** infra
**Owner Role:** Fullstack
**Parent Epic:** EPIC-04

**Scores:**

- Impact: 5
- Effort: 3
- Expertise: 3
- Risk: 2
- Novelty: 4
- Priority Score: 1.67

**Scope:**
Expose broadside commands as MCP tools, allowing Claude instances to orchestrate broadside sessions programmatically. "Agent spawns agents."

**Implementation Steps:**

1. Create `mcp-server/` directory with simple HTTP/stdio MCP server
2. Implement tools: `broadside_launch`, `broadside_broadcast`, `broadside_status`, `broadside_wait`
3. Each tool wraps the corresponding CLI command
4. Return structured JSON responses (leverage existing `--json` flags)
5. Document MCP server setup in README
6. Add `broadside mcp` command to start the MCP server

**Acceptance Criteria:**

- [ ] MCP server exposes broadside commands as tools
- [ ] `broadside_launch` tool creates broadside session from MCP call
- [ ] `broadside_status` returns JSON pane status
- [ ] Works with Claude Code via `mcp.json` configuration

**Test Plan:**

- Level: Integration
- Location: `tests/mcp_server.test.sh`
- Scenarios: Tool invocation, JSON response validation, error handling

**Targets / Search:** `mcp`, `tool`, `integration`, `server`, `orchestration`

**Experiment:**

- Category: creative
- Small Experiment (1-2 hours): Create minimal stdio MCP server that wraps `broadside status`
- Success Metric: Claude Code can call `broadside_status` and receive valid JSON
- Rollback Plan: Remove MCP server, broadside remains CLI-only

---

### IMP-010: Agent-to-Agent Messaging

**ID:** IMP-010
**Kind:** improvement
**Category:** Moonshot
**Type:** feature
**Area:** backend
**Owner Role:** Fullstack
**Parent Epic:** EPIC-03

**Scores:**

- Impact: 5
- Effort: 4
- Expertise: 4
- Risk: 4
- Novelty: 5
- Priority Score: 1.25

**Scope:**
Create a shared message bus for cross-pane communication. Agents can publish discoveries ("Found auth pattern in utils/auth.ts") and subscribe to relevant topics.

**Implementation Steps:**

1. Create `~/.config/broadside/message-bus/` directory structure
2. Messages stored as files: `<topic>/<timestamp>-<pane-id>.txt`
3. Add `broadside msg publish --topic <name> --text <message>` command
4. Add `broadside msg subscribe --topic <name>` (returns recent messages)
5. Inject hook: agents check for new messages periodically
6. Support topics: `discoveries`, `errors`, `requests`, `completions`
7. Add garbage collection for old messages (TTL)

**Acceptance Criteria:**

- [ ] `broadside msg publish` creates message file
- [ ] `broadside msg subscribe` returns messages for topic
- [ ] Agents can be prompted to check message bus
- [ ] Messages auto-expire after configurable TTL

**Test Plan:**

- Level: Integration
- Location: `tests/message_bus.test.sh`
- Scenarios: Publish/subscribe flow, topic filtering, TTL expiration

**Targets / Search:** `message-bus`, `cross-pane`, `coordination`, `pubsub`

**Experiment:**

- Category: moonshot
- Small Experiment (1-2 hours): Create file-based pub/sub with 2 manual agents sharing discoveries
- Success Metric: Agent B correctly receives and acts on Agent A's published message in 60% of tests
- Rollback Plan: Remove messaging, coordinate agents via manual context injection

---

## Rationale for #1 (Parallel Test Runner)

The **Parallel Test Runner** (IMP-001) delivers the highest immediate value-to-effort ratio for 10x development. Test suites are often the bottleneck in CI/CD and local development—a 30-minute test suite can become 5 minutes across 6 agents. This feature:

1. **Directly multiplies developer velocity** without requiring changes to agent behavior
2. **Builds on existing primitives** (launch, broadcast, capture, aggregate)
3. **Low risk** since test isolation is well-understood
4. **Immediate adoption** in any project with tests

Compared to more ambitious features like Agent-to-Agent Messaging (IMP-010), the test runner can ship quickly and demonstrate broadside's value as a legitimate 10x multiplier tool.

---

## Notes / Assumptions

1. **Test runner interoperability:** Assumes common test runners (jest, pytest, go test) support listing tests and running subsets. May need per-runner adapters.

2. **MCP Server:** Assumes TypeScript/Node.js is acceptable for the MCP server implementation, or could use Python if preferred.

3. **Message bus simplicity:** File-based messaging chosen over Redis/sockets for zero-dependency operation. May need optimization for high-throughput scenarios.

4. **Worktree foundation:** Many features assume worktrees are used, which provides natural isolation. Non-worktree multi-directory use cases should still work but may have file conflict risks.

5. **Claude CLI dependency:** Features like MCP integration and multi-stage pipelines may benefit from Claude's tool-use capabilities, which are provider-specific.
