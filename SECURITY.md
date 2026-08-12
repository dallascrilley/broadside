# Security Policy

## What Broadside does

Broadside is a local Bash CLI. It runs entirely on your machine, makes no
network requests of its own, and collects no telemetry or analytics. There is no
daemon and no server.

All state is written under your home directory:

- `~/.config/broadside/current-session.json` — active session metadata
- `~/.config/broadside/events.jsonl` — local event log (disable with `--events-off`)
- `~/.config/broadside/recipes/` — saved workflows

Captured pane output is written only to the output directory you specify.

## What Broadside drives

Broadside launches AI coding CLIs (`claude`, `codex`, `gemini`, `opencode`) in
tmux panes and sends them your prompts. Those tools make their own network calls
and are governed by their own privacy and security policies. Anything you
broadcast, dispatch, or aggregate is handled by the provider CLI you selected —
review what you send when working in directories that contain secrets.

Broadside also executes shell you give it: `--on-complete` callbacks and recipe
commands run with your privileges. Only run recipes you trust.

## Reporting a vulnerability

Report security issues privately by email to **dallas@dallascrilley.com**, or by
opening an issue at https://github.com/dallascrilley/broadside/issues for
non-sensitive problems.

Please include the version (`broadside --version`), your OS and Bash version,
and steps to reproduce. This is a personal project maintained best-effort —
expect an initial response within a few days rather than on a formal SLA.
