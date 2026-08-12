#!/bin/bash
set -euo pipefail

grep -q -- "--codex" commands/launch.sh
grep -q -- "--gemini" commands/launch.sh
grep -q -- "--opencode" commands/launch.sh

grep -q -- "--codex" broadside
grep -q -- "--gemini" broadside
grep -q -- "--opencode" broadside
