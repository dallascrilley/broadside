# tmux-wizard Refactoring Plan

This document outlines a strategy to improve the maintainability, extensibility, and robustness of the `tmux-wizard` codebase.

## 1. High-Impact Refactorings (Immediate Priority)

### **A. Enforce `jq` as a Hard Dependency**
- **Issue:** Manual JSON string construction in `lib/common.sh` (e.g., `json_escape_string`) is brittle and prone to escaping bugs.
- **Action:** Remove manual JSON construction logic. Require `jq` in `check_deps`. Update `install.sh` and `--help` text so dependency failures are clear and immediate.
- **Benefit:** Simplifies code, eliminates a large class of potential bugs, and ensures valid JSON output for `capture` and `aggregate`.

### **B. Modularize Provider System (Plugin Architecture)**
- **Issue:** Hardcoded `case` statements for providers (`claude`, `gemini`, etc.) in `lib/common.sh` make adding new providers difficult.
- **Action:** Extract provider logic into `lib/providers/*.sh`. Use dynamic dispatch (e.g., `provider_${name}_cmd`) instead of `case` switches. Define a minimal provider interface in `lib/providers/base.sh` and validate required functions at runtime with a single, clear error path.
- **Benefit:** Adheres to the Open/Closed Principle. Adding a new AI provider only requires adding one small file.

### **C. Decouple `launch` and `broadcast` Commands**
- **Issue:** Both `launch.sh` and `broadcast.sh` contain large "God Functions" (~200 lines) handling parsing, logic, and UI.
- **Action:** Split these into separate logical phases: `parse_args`, `validate`, `plan`, `execute_logic`, and `render_ui`. Keep a compatibility shim in `lib/common.sh` during migration to avoid touching every command at once.
- **Benefit:** Easier to unit test specific logic (like Git filtering) without triggering tmux commands.

---

## 2. Design Pattern Recommendations

| Pattern | Application |
| :--- | :--- |
| **Adapter** | Create a standard interface for AI CLI providers. |
| **Strategy** | Encapsulate different broadcasting methods (Sync vs. Iterative) as interchangeable strategies. |
| **Event Stream** | Keep events as structured JSONL; avoid OO "Observer" complexity in Bash. |

---

## 3. Simplification Opportunities

- **Guard Clauses:** Replace nested `if` blocks in `cmd_launch` with early returns for invalid patterns or missing directories.
- **Bash Version Decision:** `/bin/bash` on macOS is 3.2. If we want associative arrays, enforce Bash 4+ (update shebang to `/usr/bin/env bash`, version checks in `check_deps`, and install docs). Otherwise keep logic portable and avoid `declare -A`.
- **Regex-based Status Detection:** Move the hardcoded prompt strings in `detect_pane_status` to a configurable array or regex list to prevent breakage when external CLI tools update their UI.

---

## 4. Proposed Architecture

```text
lib/
├── core.sh          # Global constants, Logging, Error handling
├── tmux_ops.sh      # Pure wrappers for tmux commands
├── git_utils.sh     # Logic for directory/branch filtering
├── providers/       # Directory for provider-specific "plugins"
│   ├── base.sh      # Provider interface/defaults + validation
│   ├── claude.sh
│   └── gemini.sh
├── templates.sh     # Prompt/template expansion
└── ui/              # Formatting, tables, and color handling
```

`lib/common.sh` becomes a thin facade that sources modules and preserves existing function names during the migration.

---

## 5. Implementation Guide (Step-by-Step)

### Phase 1: Setup & Safety
1. **Baseline Tests:** Ensure the current test suite (`bats tests/`) passes.
2. **Decide Bash Version Policy:** Either enforce Bash 4+ (update shebang, `check_deps`, and install docs) or keep portable patterns.
3. **Enforce `jq`:** Add to `check_deps`, update `install.sh`, and refresh help text to mention `jq` is required.

### Phase 2: Modularize UI
1. **Move UI Helpers:** Move all `log_*` and color variables from `common.sh` to `lib/ui.sh`.
2. **Wire Facade:** Keep `common.sh` exporting existing names for backwards compatibility.

### Phase 3: Provider Refactor
1. **Create `lib/providers/`** and move Claude/Gemini logic there.
2. **Add `base.sh` Interface:** Define required functions and validation.
3. **Dynamic Dispatch:** Replace `case` switches with `provider_${name}_*` calls.

### Phase 4: Logic Extraction
1. **Git Filtering:** Extract Git filtering logic from `launch.sh` into `lib/git_utils.sh`.
2. **Template Expansion:** Extract template expansion logic from `broadcast.sh` into `lib/templates.sh` (already partially done).

### Phase 5: Modernization
1. **Delete Manual JSON Builders:** Remove `json_escape_string` and related helpers.
2. **Harden `detect_pane_status`:** Use configurable regex list for prompt detection.

---

## 6. Verification Plan

### Tests to Strengthen
- **JSON Integrity:** `wizard capture | jq .` to verify valid output across all possible AI responses (including emojis/newlines).
- **Mock Provider:** Create a `mock` provider to test `launch` and `broadcast` without hitting real APIs.
- **Missing Provider Error Path:** Add a test that verifies a clean error when a provider is unknown or missing required functions.
- **Layout Stress Test:** Verify `launch --max 16` handles tmux tiling correctly.

### Maintainability Success Metrics
- **Cyclomatic Complexity:** Reduce nesting depth of `cmd_launch` from 5+ levels to max 2.
- **Loc Count:** Reduce `lib/common.sh` from current size by at least 40% through modularization.
