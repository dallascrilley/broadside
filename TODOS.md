# TODOs

## Completed

- [x] **Add test coverage for new commands** (M, High) — PR #26
- [x] **Add session resume** (S, Medium) — PR #25
- [x] **Reduce jq hard dependency** (M, Medium) — PR #25

## Next Up

- [ ] **Add retry/recovery for failed pane operations** (M, High) — Issue #23
  Auto-retry with backoff when broadcast times out, capture fails, or a pane exits. Pipeline and plan commands chain multi-step workflows where a single pane failure silently breaks the chain. Use events log to record retry attempts.

- [ ] **Add completion callback on workflow finish** (S, Medium) — Issue #24
  `--on-complete <command>` flag for `wait` and `pipeline` that runs a shell command when all panes idle. Enables Slack notifications, CI integration, custom scripts. Start with command callbacks (zero-dep); add URL webhooks (curl) later.
