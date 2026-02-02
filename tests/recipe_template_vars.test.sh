#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)"
TMP_DIR="$(mktemp -d)"
REPO_DIR="$TMP_DIR/repo"

mkdir -p "$REPO_DIR"
git -C "$REPO_DIR" init -q
git -C "$REPO_DIR" checkout -b template-vars -q

# shellcheck source=../lib/templates.sh
source "$ROOT_DIR/lib/templates.sh"

today="$(date +%Y-%m-%d)"
result="$(expand_recipe_template "Branch {{GIT_BRANCH}} on {{DATE}} in {{REPO_NAME}}" "$REPO_DIR")"

echo "$result" | grep -q "Branch template-vars"
echo "$result" | grep -q "on $today"
echo "$result" | grep -q "in repo"

unknown="$(expand_recipe_template "Keep {{UNKNOWN_VAR}} as-is" "$REPO_DIR")"
if [[ "$unknown" != "Keep {{UNKNOWN_VAR}} as-is" ]]; then
  echo "FAIL: unknown variable was modified"
  exit 1
fi

rm -rf "$TMP_DIR"
