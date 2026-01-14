#!/bin/bash
set -euo pipefail

grep -q -- "--codex" commands/launch.sh
grep -q -- "--gemini" commands/launch.sh
grep -q -- "--opencode" commands/launch.sh

grep -q -- "--codex" wizard
grep -q -- "--gemini" wizard
grep -q -- "--opencode" wizard
