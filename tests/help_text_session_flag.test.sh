#!/bin/bash
set -euo pipefail

grep -q -- "--session" wizard
grep -q -- "plan" wizard

