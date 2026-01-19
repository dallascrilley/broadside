#!/bin/bash
set -euo pipefail

grep -q -- "--panes-only" commands/launch.sh
grep -q -- "--no-agents" commands/launch.sh

