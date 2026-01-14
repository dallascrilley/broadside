#!/bin/bash
set -euo pipefail

grep -q -- "--codex" README.md
grep -q -- "--gemini" README.md
grep -q -- "--opencode" README.md

grep -q -- "--codex" QUICKSTART.md
grep -q -- "--gemini" QUICKSTART.md
grep -q -- "--opencode" QUICKSTART.md
