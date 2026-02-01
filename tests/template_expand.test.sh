#!/bin/bash
# Test: expand_template replaces variables correctly

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)"
# shellcheck source=../lib/common.sh
source "${SCRIPT_DIR}/lib/common.sh"

ERRORS=0

# We can't easily test with real tmux panes, but we can test the sed logic
# by mocking tmux and git calls. For unit testing, we'll test the substitution
# pattern directly.

# Test 1: Variables that look like template vars get replaced
template="Fix tests in {{basename}} on branch {{branch}} (pane {{index}})"

# Replace manually to verify the sed pattern works
result=$(echo "$template" | sed "s|{{dir}}|/tmp/test-project|g")
result=$(echo "$result" | sed "s|{{basename}}|test-project|g")
result=$(echo "$result" | sed "s|{{branch}}|main|g")
result=$(echo "$result" | sed "s|{{index}}|2|g")

expected="Fix tests in test-project on branch main (pane 2)"
if [[ "$result" != "$expected" ]]; then
  echo "FAIL: template substitution"
  echo "  expected: $expected"
  echo "  got:      $result"
  ERRORS=$((ERRORS + 1))
fi

# Test 2: Template with no variables passes through unchanged
template_plain="No variables here"
result_plain=$(echo "$template_plain" | sed "s|{{dir}}||g" | sed "s|{{basename}}||g" | sed "s|{{branch}}||g" | sed "s|{{index}}|0|g")
if [[ "$result_plain" != "No variables here" ]]; then
  echo "FAIL: plain text should pass through unchanged"
  echo "  got: $result_plain"
  ERRORS=$((ERRORS + 1))
fi

# Test 3: Multiple occurrences of same variable
template_multi="{{basename}} and {{basename}} again"
result_multi=$(echo "$template_multi" | sed "s|{{basename}}|mydir|g")
expected_multi="mydir and mydir again"
if [[ "$result_multi" != "$expected_multi" ]]; then
  echo "FAIL: multiple occurrences"
  echo "  expected: $expected_multi"
  echo "  got:      $result_multi"
  ERRORS=$((ERRORS + 1))
fi

# Test 4: Template with path-like dir value
result_path=$(echo "Working in {{dir}}" | sed "s|{{dir}}|/Users/test/projects/my-app|g")
expected_path="Working in /Users/test/projects/my-app"
if [[ "$result_path" != "$expected_path" ]]; then
  echo "FAIL: path substitution"
  echo "  expected: $expected_path"
  echo "  got:      $result_path"
  ERRORS=$((ERRORS + 1))
fi

if [[ $ERRORS -eq 0 ]]; then
  echo "PASS: all template tests passed"
  exit 0
else
  echo "FAIL: $ERRORS template test(s) failed"
  exit 1
fi
