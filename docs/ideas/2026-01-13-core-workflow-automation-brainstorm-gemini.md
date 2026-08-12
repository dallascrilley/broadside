# Core Workflow Automation: Feature Brainstorm

## Focus Summary

**Purpose:**
`broadside` currently acts as a powerful "force multiplier" CLI, allowing parallel execution of AI agents. The current focus is to evolve the tool from a raw utility into a robust **Developer Automation Platform**. This involves lowering the barrier to entry for defining workflows (recipes), improving real-time observability (dashboard), and enabling autonomous error handling (self-healing), thereby transforming it from a "command broadcaster" to an "intelligent orchestrator."

**Key Flows:**
- **Recipe Creation:** Moving from manual YAML editing to interactive generation.
- **Execution Monitoring:** Moving from raw tmux attachment to a structured status dashboard.
- **Outcome Verification:** Moving from manual log reading to automated reporting and self-correction.

**Constraints & Risks:**
- **Dependency on `tmux`:** UI enhancements must play nice with tmux's rendering.
- **State Management:** "Self-healing" requires parsing unstructured LLM output, which is non-deterministic.
- **Performance:** Monitoring N panes in real-time can be resource-intensive in bash.

---

## Candidate Brainstorm (Unfiltered)

1.  **Interactive Recipe Builder:** CLI broadside to step users through creating a YAML recipe.
2.  **Live TUI Dashboard:** A real-time overview of all active panes (Status, Last Output).
3.  **Self-Healing Workflows:** Automatically retry/fix when an agent encounters an error.
4.  **Natural Language Recipe Generator:** Use AI to write the recipe YAML from a user description.
5.  **Smart Target Filtering:** Select directories based on file existence (`package.json`) or git branch.
6.  **Visual Diff Reporting:** Generate an HTML report showing code changes across all repositories.
7.  **Structured JSON Output:** Machine-readable output for pipeline integration.
8.  **Variable Injection:** Support `{{BRANCH}}`, `{{DATE}}` placeholders in prompts.
9.  **Global Search:** Grep across all active pane buffers.
10. **Session Persistence:** Save/Resume broadside sessions across reboots.
11. **Parallel Throttling:** Limit concurrent active panes to avoid rate limits.
12. **"Follow Mode":** Interactively broadcast keystrokes to a subset of panes.
13. **Post-Process Hooks:** Run shell scripts after a recipe completes (e.g., git commit).
14. **Dependency Graphing:** Visualize dependencies between scanned repos.
15. **Context Teleportation:** Copy a file from one repo to all others via broadcast.

---

## Top Features (Ranked)

| # | ID | Title | Cat. | Impact | Effort | Exp. | Risk | Novelty | Priority | Targets / Search |
|---:|---|---|---|---:|---:|---:|---:|---:|---:|---|
| 1 | FEAT-001 | Interactive Recipe Builder | Conventional | 5 | 2 | 2 | 1 | 2 | 2.50 | `broadside recipe create`, `TUI` |
| 2 | FEAT-002 | Live TUI Dashboard | Conventional | 5 | 3 | 3 | 2 | 3 | 1.67 | `broadside monitor`, `observability` |
| 3 | FEAT-003 | Smart Target Filtering | Conventional | 4 | 2 | 2 | 1 | 2 | 2.00 | `broadside launch --filter`, `glob` |
| 4 | FEAT-004 | Self-Healing Workflows | Moonshot | 5 | 5 | 5 | 4 | 5 | 1.00 | `auto-fix`, `loop`, `agentic` |
| 5 | FEAT-005 | Natural Language Recipe Gen | Creative | 4 | 3 | 3 | 2 | 4 | 1.33 | `broadside recipe generate`, `LLM` |
| 6 | FEAT-006 | Visual Diff Reports | Creative | 4 | 3 | 2 | 2 | 4 | 1.33 | `broadside report`, `html`, `diff` |
| 7 | FEAT-007 | Structured JSON Output | Conventional | 3 | 1 | 2 | 1 | 1 | 3.00 | `json`, `pipeline`, `integration` |

*(Note: Although JSON Output has a higher raw score due to low effort, Recipe Builder is ranked #1 for its strategic value in user adoption.)*

---

## Detailed Selected Features

### 1. Interactive Recipe Builder
**ID:** FEAT-001
**Type:** feature
**Category:** Conventional
**Area:** frontend (CLI)

**User Value:**
Eliminates the friction of manually editing YAML files or remembering the schema. Users can quickly "freeze" a common workflow into a reusable asset without leaving the terminal flow.

**Scope:**
- **In:** `broadside recipe create` command, TUI prompts for Name, Model, Directory Pattern, and System Prompt. Validation of inputs.
- **Out:** GUI editor, complex conditional logic editing.

**Implementation Steps:**
1. Create `commands/recipe_create.sh`.
2. Implement `read -p` loops or use `gum` (if available, else fallback) to gather inputs.
3. Validate inputs (ensure name is safe, model is valid).
4. Generate the YAML content string.
5. Write to `~/.config/broadside/recipes/<name>.yaml`.
6. Print success message with `broadside recipe run <name>` hint.

**Acceptance Criteria:**
- [ ] Running `broadside recipe create` initiates a Q&A session.
- [ ] User can specify Name, Model, and Prompt.
- [ ] A valid YAML file is created in the config directory.
- [ ] The new recipe is immediately listed in `broadside recipe list`.

**Experiment:** None

---

### 2. Live TUI Dashboard
**ID:** FEAT-002
**Type:** feature
**Category:** Conventional
**Area:** frontend (CLI)

**User Value:**
Provides a "Mission Control" view. Instead of attaching to a chaotic tmux session with 10+ panes, the user sees a clean summary table of which repos are processing, which are done, and the last status line.

**Scope:**
- **In:** `broadside monitor` command. Table view. Auto-refresh.
- **Out:** Interactive control (killing panes) from the dashboard (v1 is read-only).

**Implementation Steps:**
1. Create `commands/monitor.sh`.
2. Use `tmux list-panes` with format strings to extract status.
3. Parse the last line of the capture buffer for each pane.
4. Render a formatted table using `printf` or `column`.
5. Wrap in a `watch` or `while true; sleep 1; clear` loop.

**Acceptance Criteria:**
- [ ] `broadside monitor` displays a table of all active broadside panes.
- [ ] Table columns: ID, Directory, Status (Running/Idle), Last Output.
- [ ] View updates automatically.
- [ ] Ctrl+C exits cleanly.

**Experiment:** None

---

### 3. Smart Target Filtering
**ID:** FEAT-003
**Type:** feature
**Category:** Conventional
**Area:** backend

**User Value:**
Prevents wasted tokens and errors by ensuring commands only run on relevant repositories. Users can target "only TypeScript projects" or "only repos on the 'dev' branch".

**Scope:**
- **In:** New flags `--filter-has-file`, `--filter-branch`. Logic to check conditions before creating a pane.
- **Out:** Complex boolean logic (`AND`/`OR` groups).

**Implementation Steps:**
1. Update `commands/launch.sh` argument parsing.
2. Implement a `check_filter` function in `lib/common.sh`.
3. For `--filter-has-file`, use `[[ -f "$dir/$file" ]]`.
4. For `--filter-branch`, use `git -C "$dir" branch --show-current`.
5. Filter the list of directories before passing to the tmux loop.

**Acceptance Criteria:**
- [ ] `broadside launch --filter-has-file package.json` skips non-JS folders.
- [ ] `broadside launch --filter-branch main` only targets main branch repos.
- [ ] Launch summary shows how many directories were skipped.

**Experiment:** None

---

### 4. Self-Healing Workflows
**ID:** FEAT-004
**Type:** feature
**Category:** Moonshot
**Area:** backend

**User Value:**
Transforms the tool from "fire and forget" to "fire and ensure". If a command fails (e.g., a lint error), the agent automatically attempts to fix it without user intervention.

**Scope:**
- **In:** `max_retries` config in recipes. Logic to grep output for failure patterns. Loop to re-broadcast "Fix this" prompt.
- **Out:** Infinite loops (hard cap on retries). Complex multi-stage reasoning.

**Implementation Steps:**
1. Modify `commands/wait.sh` or create `commands/run_loop.sh`.
2. After `wait`, run `capture`.
3. Check capture output against a failure regex (e.g., "Error:", "Failed").
4. If match && retries < max:
   - Broadcast "The previous command failed with errors. Please fix the code and re-run."
   - Increment retry counter.
   - Goto Step 2.
5. Else: Finish.

**Acceptance Criteria:**
- [ ] Recipe can specify `auto_heal: true`.
- [ ] If agent output contains error keywords, a fix prompt is automatically sent.
- [ ] Loop terminates after success or max retries.

**Experiment:**
- **Category:** moonshot
- **Small Experiment:** Manual script that greps a log file for "error" and triggers a "fix" echo.
- **Success Metric:** >50% of simple syntax errors are fixed automatically in a test suite.
- **Rollback Plan:** Disable feature flag; revert to single-pass execution.

---

### 5. Natural Language Recipe Gen
**ID:** FEAT-005
**Type:** feature
**Category:** Creative
**Area:** frontend (CLI)

**User Value:**
Lowers the barrier to entry significantly. Users don't need to know how to structure the YAML or write the perfect system prompt; they just describe their intent.

**Scope:**
- **In:** `broadside recipe generate "<intent>"`. Calls LLM to produce YAML.
- **Out:** Direct execution (it should save to file for review first).

**Implementation Steps:**
1. Create `commands/recipe_generate.sh`.
2. Construct a meta-prompt: "You are an expert at writing broadside recipes. Output valid YAML..."
3. Call `claude` (or configured model) with the user's intent.
4. Extract the YAML block from the response.
5. Save to `~/.config/broadside/recipes/generated-<timestamp>.yaml`.

**Acceptance Criteria:**
- [ ] `broadside recipe generate "Check for secrets"` creates a valid YAML file.
- [ ] The generated recipe includes a relevant system prompt for the agent.
- [ ] The generated recipe has a descriptive name and description.

**Experiment:**
- **Category:** creative
- **Small Experiment:** Test with 3 distinct intents (Audit, Refactor, Docs) and verify YAML validity.
- **Success Metric:** Generated YAML is valid and runnable without edit 80% of the time.
- **Rollback Plan:** Remove the command.

---

### 6. Visual Diff Reports
**ID:** FEAT-006
**Type:** feature
**Category:** Creative
**Area:** backend

**User Value:**
Reading terminal output from 10 repos is hard. A visual HTML report showing "Before vs After" for changed files allows rapid review of bulk AI changes.

**Scope:**
- **In:** `broadside report --diff`. Generates static HTML.
- **Out:** Hosting the report. Interactive IDE integration.

**Implementation Steps:**
1. Create `commands/report.sh`.
2. Iterate through target directories.
3. Run `git diff` (or check modified files).
4. Generate a simple HTML file with syntax highlighting (using a CDN lib like Prism or simple CSS).
5. Open the HTML file in the default browser.

**Acceptance Criteria:**
- [ ] `broadside report` generates an `index.html` file.
- [ ] Report lists all modified files across all managed repos.
- [ ] Clicking a file shows the diff.
- [ ] Zero changes results in an "All clean" message.

**Experiment:**
- **Category:** creative
- **Small Experiment:** Generate a static HTML page from a single `git diff` output.
- **Success Metric:** Report renders correctly in Chrome/Safari.
- **Rollback Plan:** None (it's a standalone output command).

---

### 7. Structured JSON Output
**ID:** FEAT-007
**Type:** feature
**Category:** Conventional
**Area:** backend

**User Value:**
Enables `broadside` to be a step in a larger CI/CD or automation pipeline. Other tools can parse the results of the mass-agent execution.

**Scope:**
- **In:** `--json` flag for `capture` and `aggregate`.
- **Out:** JSON schema validation (keep it simple first).

**Implementation Steps:**
1. Modify `commands/capture.sh`.
2. Instead of printing raw text, construct a JSON object.
3. Structure: `[ { "dir": "/path/to/repo", "status": "success", "output": "..." } ]`.
4. Use `jq` (if available) or careful string formatting to ensure valid JSON.

**Acceptance Criteria:**
- [ ] `broadside capture --json` outputs valid JSON.
- [ ] Output can be piped to `jq .[0].output`.
- [ ] Special characters in output are correctly escaped.

**Experiment:** None

---

## Rationale for #1 (Interactive Recipe Builder)

While the dashboard (#2) and self-healing (#4) are flashy, the **Interactive Recipe Builder** addresses the most immediate friction point: usability. Currently, users must manually author YAML files to save workflows, which discourages reuse and experimentation. By making recipe creation effortless and interactive, we structurally improve the tool's "stickiness" and encourage users to build a library of reusable agentic workflows, laying the foundation for all advanced features.
