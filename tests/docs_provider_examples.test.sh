#!/bin/bash
set -euo pipefail

grep -q -- "--codex" README.md
grep -q -- "--gemini" README.md
grep -q -- "--opencode" README.md

grep -q -- "--codex" QUICKSTART.md
grep -q -- "--gemini" QUICKSTART.md
grep -q -- "--opencode" QUICKSTART.md

# github.com/opencode/cli is a 404 - the OpenCode CLI lives elsewhere. Checked
# offline so the suite needs no network.
if grep -q "github.com/opencode/cli" README.md; then
  echo "FAIL: README links the dead OpenCode URL github.com/opencode/cli"
  exit 1
fi
grep -q "github.com/anomalyco/opencode" README.md
