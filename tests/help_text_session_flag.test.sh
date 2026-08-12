#!/bin/bash
set -euo pipefail

grep -q -- "--session" broadside
grep -q -- "plan" broadside

