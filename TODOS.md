# TODOs

## Next Up

- [ ] **Add test coverage for new commands** (M, High)
  `dispatch`, `pipeline`, `events`, `cleanup`, `monitor`, `report` shipped with minimal tests. Write tests for dispatch edge cases, pipeline step sequencing, events emission/filtering, cleanup safety. 18 tests exist for 15 commands — gap is growing.

- [ ] **Add retry/recovery for failed pane operations** (M, High)
  Auto-retry with backoff when broadcast times out, capture fails, or a pane exits. Pipeline and plan commands chain multi-step workflows where a single pane failure silently breaks the chain. Use events log to record retry attempts.

- [ ] **Add session resume** (S, Medium)
  `wizard resume` or `wizard launch --resume` to re-attach to an existing session without re-spawning panes. Session state already persists in `~/.config/tmux-wizard/current-session.json`; tmux sessions survive detach natively. Must handle stale session files (tmux session killed externally).

- [ ] **Reduce jq hard dependency** (M, Medium)
  Add pure-bash JSON fallbacks for critical paths (session metadata read/write, events filtering). `aggregate`, `events`, and `pipeline` use jq without graceful degradation. Scope to read-only ops on known schemas.

- [ ] **Add completion callback on workflow finish** (S, Medium)
  `--on-complete <command>` flag for `wait` and `pipeline` that runs a shell command when all panes idle. Enables Slack notifications, CI integration, custom scripts. Start with command callbacks (zero-dep); add URL webhooks (curl) later.
