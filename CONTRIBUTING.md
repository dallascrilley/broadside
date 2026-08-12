# Contributing to Broadside

Broadside is Bash on top of `tmux`. There is no build step and no dependency
install — clone the repo and run `./broadside` directly.

## Prerequisites

- `bash` and [`tmux`](https://github.com/tmux/tmux)
- [`shellcheck`](https://www.shellcheck.net/) (`brew install shellcheck`) — CI
  requires it
- `jq` for the commands that read session/event JSON
- At least one AI CLI (`claude`, `codex`, `gemini`, or `opencode`) if you want
  to exercise `launch` end to end

## Running tests

```bash
./scripts/test
```

Runs every `tests/*.test.sh` and prints a pass/fail line per file. A test is a
plain Bash script that exits non-zero on failure — there is no test framework.
Set `VERBOSE=1` to dump the output of the first failure.

To debug one test, run it directly:

```bash
bash tests/json_output.test.sh
```

## Running the full quality gate

```bash
QA_STRICT=1 ./scripts/qa
```

`scripts/qa` runs two gates:

1. **shellcheck** over `broadside`, `lib/*.sh`, `lib/providers/*.sh`, and
   `commands/*.sh` with `-x -s bash`. `QA_STRICT=1` adds `-S warning`, so
   warnings fail the build.
2. **tests** — the same files `./scripts/test` runs.

`QA_FAIL_FAST=1` stops at the first failure. CI runs exactly
`QA_STRICT=1 QA_FAIL_FAST=1 ./scripts/qa` on every push and pull request against
`main` (`.github/workflows/qa.yml`), so run that locally before opening a PR.

## Shellcheck expectations

- Your change must be clean at `-S warning`. Do not lower the gate.
- `-x` is on, so `source` targets are followed. Annotate every non-literal
  source with a directive, matching the existing style:

  ```bash
  # shellcheck source=lib/ui.sh
  source "$SCRIPT_DIR/lib/ui.sh"
  ```

- Disable a check narrowly — at the smallest scope that works, with the specific
  code (`# shellcheck disable=SC2034`), never blanket-disabled.

## Code layout

- `broadside` — entry point: global flag parsing, then dispatch to a subcommand.
- `lib/common.sh` — shared config and helpers; sources the other `lib/*.sh`
  modules. `lib/ui.sh` owns colors, logging, and `die()`.
- `commands/<name>.sh` — one file per subcommand, sourced lazily by the
  dispatcher. Each exports `cmd_<name>` and a `cmd_<name>_usage` help function.
- `lib/providers/` — per-provider (claude/codex/gemini/opencode) command
  construction.

Adding a subcommand means: a new `commands/<name>.sh` with both functions, a
`case` arm in `broadside`, and a line in the top-level `usage()` heredoc.

## Adding a test

Create `tests/<what-it-checks>.test.sh`:

```bash
#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)"

# shellcheck source=lib/common.sh
source "$ROOT_DIR/lib/common.sh"

# ... exercise the behavior; exit non-zero on failure
```

Tests must be self-contained and must not require a live tmux session or a real
AI CLI — stub external binaries on `PATH` or use a `mktemp -d` sandbox, as the
existing tests do. `./scripts/qa` picks the file up automatically.

## Pull requests

- Branch off `main`; one PR per logical change.
- Commit messages follow [Conventional Commits](https://www.conventionalcommits.org/):
  `feat(launch): ...`, `fix(recipe): ...`, `docs: ...`, `chore: ...`,
  `refactor: ...`, `test: ...`.
- Include the QA result in the PR description, and update `README.md` /
  `README.md` / `QUICKSTART.md` when you change a command, flag, or exit code.
- CI must be green before merge.

## License

Contributions are licensed under the MIT License (see `LICENSE`).
