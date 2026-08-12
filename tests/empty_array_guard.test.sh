#!/bin/bash
# Regression guard: on bash 3.2 (stock macOS /bin/bash), expanding an empty
# array as "${arr[@]}" under `set -u` is an *error*:
#
#   $ /bin/bash -uc 'a=(); printf "%s\n" "${a[@]}"'
#   bash: a[@]: unbound variable
#
# Bash 4.4+ made that expansion legal, so the bug is invisible on a modern
# Homebrew bash and only shows up for cold users on the stock interpreter.
# Command files are sourced by callers that do run with `set -u` (every
# tests/*.test.sh does), so the guarded idiom is required:
#
#   "${arr[@]+"${arr[@]}"}"
#
# Gate 1 statically flags any array that is declared empty (`arr=()`) and later
# expanded as a bare "${arr[@]}" in the same file.
# Gate 2 functionally proves the idiom under a real bash 3.x when present.
set -eo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)"
ERRORS=0

SCAN_FILES=("$ROOT_DIR/broadside")
for f in "$ROOT_DIR"/lib/*.sh "$ROOT_DIR"/lib/providers/*.sh "$ROOT_DIR"/commands/*.sh; do
  [[ -f "$f" ]] && SCAN_FILES+=("$f")
done

if [[ ${#SCAN_FILES[@]} -lt 2 ]]; then
  echo "FAIL: found no shell sources to scan under $ROOT_DIR"
  ERRORS=$((ERRORS + 1))
fi

# ---------------------------------------------------------------------------
# Gate 1: no bare "${arr[@]}" for arrays that can legitimately be empty
# ---------------------------------------------------------------------------
#
# ${#arr[@]}, ${!arr[@]} and ${arr[*]} are safe under `set -u` even when empty,
# so only the bare value expansion is flagged.

for file in "${SCAN_FILES[@]}"; do
  # Names declared empty: `arr=()`, `local arr=()`, `declare arr=()`.
  names=$(sed -E -n 's/^[[:space:]]*(local[[:space:]]+|declare[[:space:]]+|typeset[[:space:]]+)?([A-Za-z_][A-Za-z0-9_]*)=\(\)[[:space:]]*(#.*)?$/\2/p' "$file" | sort -u)
  [[ -n "$names" ]] || continue

  while IFS= read -r name; do
    [[ -n "$name" ]] || continue
    # Strip the guarded form first (it legitimately contains the bare
    # expansion inside itself), then anything still matching is unguarded.
    hits=$(grep -n '' "$file" \
      | sed "s|\"\${$name\[@\]+\"\${$name\[@\]}\"}\"|<GUARDED>|g" \
      | grep -F "\"\${$name[@]}\"" \
      | grep -vE '^[0-9]+:[[:space:]]*#' \
      || true)
    if [[ -n "$hits" ]]; then
      echo "FAIL: $(basename "$file"): '$name' is declared empty but expanded unguarded"
      echo "$hits" | sed "s|^|  $(basename "$file"):|"
      echo "  use: \"\${$name[@]+\"\${$name[@]}\"}\""
      ERRORS=$((ERRORS + 1))
    fi
  done <<EOF
$names
EOF
done

# ---------------------------------------------------------------------------
# Gate 2: the guarded idiom actually survives `set -u` on this interpreter
# ---------------------------------------------------------------------------

SHELLS=("$BASH")
if [[ -x /bin/bash ]] && /bin/bash -c 'exit $(( BASH_VERSINFO[0] >= 4 ))' 2>/dev/null; then
  SHELLS+=(/bin/bash)
fi

GUARD_SCRIPT='
set -euo pipefail
count() { echo "$#"; }
empty=()
full=(a b c)
echo "$(count "${empty[@]+"${empty[@]}"}")/$(count "${full[@]+"${full[@]}"}")"
'

for shell_bin in "${SHELLS[@]}"; do
  set +e
  out=$("$shell_bin" -c "$GUARD_SCRIPT" 2>&1)
  status=$?
  set -e
  if [[ $status -ne 0 ]]; then
    echo "FAIL: [$shell_bin] guarded expansion failed under set -u: $out"
    ERRORS=$((ERRORS + 1))
  elif [[ "$out" != "0/3" ]]; then
    echo "FAIL: [$shell_bin] guarded expansion arg counts = '$out', want '0/3'"
    ERRORS=$((ERRORS + 1))
  fi
done

if [[ $ERRORS -eq 0 ]]; then
  exit 0
else
  echo "FAIL: $ERRORS empty-array guard check(s) failed"
  exit 1
fi
