# Task Plan Schema (Generic)

This document describes the minimal JSON contract that `broadside plan run` can execute.

## Minimal required fields

- `worktree.base_ref` (string) — git ref used as the base for worktrees (e.g. `origin/main`, `HEAD`)
- `sessions[]` (array)
  - `session` (string) — tmux session name
  - `provider` (string, optional) — `claude` | `codex` | `gemini` | `opencode` (default: `claude`)
  - `model` (string, optional) — provider model (for `claude`: `haiku` | `sonnet` | `opus`) (default: `haiku`)
  - `sync` (boolean, optional) — whether to enable tmux synchronize-panes (default: `true`)
  - `tasks[]` (array)
    - `id` (string, optional) — stable identifier
    - `path` (string) — worktree directory (absolute or repo-relative)
    - `branch` (string) — branch name for the worktree
    - `prompt` (string, optional) — inline prompt (required unless `prompt_file` provided)
    - `prompt_file` (string, optional) — path to prompt file (absolute, plan-relative, or repo-relative)

## Example

```json
{
  "version": 1,
  "worktree": { "base_ref": "origin/main" },
  "sessions": [
    {
      "session": "broadside-haiku-demo",
      "provider": "claude",
      "model": "haiku",
      "sync": true,
      "tasks": [
        {
          "id": "bug-123",
          "path": ".worktrees/demo/wt-bug-123",
          "branch": "broadside/bug-123",
          "prompt": "Fix bug #123. Run qa. Open PR."
        }
      ]
    }
  ]
}
```

## Backward compatibility

ReviewRover-style plans that use `sessions[].directories[]` are still supported.
