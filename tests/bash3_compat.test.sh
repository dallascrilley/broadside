#!/bin/bash
# Regression guard: broadside ships #!/bin/bash scripts and must run on the
# stock macOS /bin/bash, which is 3.2.57. Bash 4+ syntax is a hard runtime
# failure there (e.g. `local -n` => "local: -n: invalid option", exit 2).
#
# Gate 1 greps the shipped code for bash-4-only constructs, so this test still
# protects the codebase when CI happens to run bash 4/5.
# Gate 2 functionally exercises output_json_array, under a real bash 3.x
# interpreter when one is present on the machine.
set -eo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)"
ERRORS=0

# ---------------------------------------------------------------------------
# Gate 1: no bash-4-only constructs in shipped code
# ---------------------------------------------------------------------------

SCAN_FILES=("$ROOT_DIR/broadside")
for f in "$ROOT_DIR"/lib/*.sh "$ROOT_DIR"/lib/providers/*.sh "$ROOT_DIR"/commands/*.sh; do
  [[ -f "$f" ]] && SCAN_FILES+=("$f")
done

if [[ ${#SCAN_FILES[@]} -lt 2 ]]; then
  echo "FAIL: found no shell sources to scan under $ROOT_DIR"
  ERRORS=$((ERRORS + 1))
fi

# "<extended regex>|||<human description>"
# Whole-line comments are stripped before matching so that prose such as
# "# Bash 3.x compatible - no mapfile" does not trip the guard.
BANNED=(
  '(local|declare|typeset)[[:space:]]+-[A-Za-z]*n|||nameref (local -n / declare -n) is bash 4.3+'
  '(local|declare|typeset)[[:space:]]+-[A-Za-z]*A|||associative array (declare -A) is bash 4.0+'
  '(^|[^[:alnum:]_])(mapfile|readarray)([^[:alnum:]_]|$)|||mapfile/readarray is bash 4.0+'
  '\$\{[A-Za-z_][A-Za-z0-9_]*(\[[^]]*\])?(,,?|\^\^?)\}|||case conversion ${var,,} / ${var^^} is bash 4.0+'
  '(local|declare|typeset)[[:space:]]+-[A-Za-z]*g|||declare -g is bash 4.2+'
  '(^|[^[:alnum:]_])coproc([^[:alnum:]_]|$)|||coproc is bash 4.0+'
  '&>>|||the &>> append-redirect operator is bash 4.0+'
  '\|&|||the |& pipe-stderr operator is bash 4.0+'
  '\$\{[A-Za-z_][A-Za-z0-9_]*(\[[^]]*\])?@[QEPAa]\}|||${var@Q} parameter transformation is bash 4.4+'
  '(^|[^[:alnum:]_])wait[[:space:]]+-n([^[:alnum:]_]|$)|||wait -n is bash 4.3+'
  '\$\{[A-Za-z_][A-Za-z0-9_]*\[-|||negative array index ${arr[-1]} is bash 4.3+'
  'shopt[[:space:]]+-s[[:space:]]+globstar|||globstar is bash 4.0+'
)

for entry in "${BANNED[@]}"; do
  pattern="${entry%%|||*}"
  label="${entry##*|||}"
  hits=$(grep -nE "$pattern" "${SCAN_FILES[@]}" 2>/dev/null | grep -vE '^[^:]+:[0-9]+:[[:space:]]*#' || true)
  if [[ -n "$hits" ]]; then
    echo "FAIL: $label"
    echo "$hits" | sed 's/^/  /'
    ERRORS=$((ERRORS + 1))
  fi
done

# ---------------------------------------------------------------------------
# Gate 2: output_json_array works without namerefs
# ---------------------------------------------------------------------------

# The exact caller shape used by capture.sh and aggregate.sh.
CHILD_SCRIPT='
set -eo pipefail
root="$1"
mode="$2"
# shellcheck source=/dev/null
. "$root/lib/common.sh"

json_items=()
case "$mode" in
  empty) ;;
  one)
    json_items+=("$(build_json_object "/tmp/a" "success" "hello")")
    ;;
  many)
    json_items+=("$(build_json_object "/tmp/a b" "success" "line1
line2")")
    json_items+=("$(build_json_object "/tmp/c" "failed" "say \"hi\"")")
    json_items+=("$(build_json_object "/tmp/d" "success" "")")
    ;;
esac

output_json_array "${json_items[@]}"
'

# Collect the interpreters to exercise: always the current bash, plus the
# system bash when it is a genuine 3.x (the stock macOS case).
SHELLS=("$BASH")
BASH3_FOUND="no"
if [[ -x /bin/bash ]] && /bin/bash -c 'exit $(( BASH_VERSINFO[0] >= 4 ))' 2>/dev/null; then
  SHELLS+=(/bin/bash)
  BASH3_FOUND="yes"
fi

assert_json() {
  local shell_bin=$1 mode=$2 filter=$3 expected=$4
  local out actual status

  set +e
  out=$("$shell_bin" -c "$CHILD_SCRIPT" _ "$ROOT_DIR" "$mode" 2>&1)
  status=$?
  set -e

  if [[ $status -ne 0 ]]; then
    echo "FAIL: [$shell_bin] output_json_array($mode) exited $status: $out"
    ERRORS=$((ERRORS + 1))
    return
  fi

  actual=$(printf '%s' "$out" | jq -r "$filter" 2>&1) || {
    echo "FAIL: [$shell_bin] output_json_array($mode) produced invalid JSON: $out"
    ERRORS=$((ERRORS + 1))
    return
  }

  if [[ "$actual" != "$expected" ]]; then
    echo "FAIL: [$shell_bin] output_json_array($mode) $filter = '$actual', want '$expected'"
    ERRORS=$((ERRORS + 1))
  fi
}

for shell_bin in "${SHELLS[@]}"; do
  # Empty array must still be a well-formed JSON array, not an error.
  assert_json "$shell_bin" empty 'type'          'array'
  assert_json "$shell_bin" empty 'length'        '0'

  assert_json "$shell_bin" one   'length'        '1'
  assert_json "$shell_bin" one   '.[0].dir'      '/tmp/a'
  assert_json "$shell_bin" one   '.[0].status'   'success'
  assert_json "$shell_bin" one   '.[0].output'   'hello'

  # Multi-element, including embedded newlines, quotes, spaces, and an empty
  # payload — the cases a naive newline-joined implementation would corrupt.
  assert_json "$shell_bin" many  'length'        '3'
  assert_json "$shell_bin" many  '.[0].dir'      '/tmp/a b'
  assert_json "$shell_bin" many  '.[0].output'   $'line1\nline2'
  assert_json "$shell_bin" many  '.[1].status'   'failed'
  assert_json "$shell_bin" many  '.[1].output'   'say "hi"'
  assert_json "$shell_bin" many  '.[2].output'   ''
done

# ---------------------------------------------------------------------------
# Gate 3: _test_partition works without namerefs
# ---------------------------------------------------------------------------

PARTITION_SCRIPT='
set -eo pipefail
root="$1"
out_dir="$2"
# shellcheck source=/dev/null
. "$root/lib/common.sh"
# shellcheck source=/dev/null
. "$root/commands/test.sh"

tests=(a b c d e f g)
_test_partition 3 "$out_dir" "${tests[@]}"
'

for shell_bin in "${SHELLS[@]}"; do
  part_dir=$(mktemp -d)

  set +e
  part_out=$("$shell_bin" -c "$PARTITION_SCRIPT" _ "$ROOT_DIR" "$part_dir" 2>&1)
  part_status=$?
  set -e

  if [[ $part_status -ne 0 ]]; then
    echo "FAIL: [$shell_bin] _test_partition exited $part_status: $part_out"
    ERRORS=$((ERRORS + 1))
  else
    # 7 tests across 3 panes, round-robin => 3 / 2 / 2
    for spec in "0:a d g" "1:b e" "2:c f"; do
      idx="${spec%%:*}"
      want="${spec#*:}"
      got=$(tr '\n' ' ' < "$part_dir/subset-$idx.txt" | sed 's/ *$//')
      if [[ "$got" != "$want" ]]; then
        echo "FAIL: [$shell_bin] _test_partition subset-$idx = '$got', want '$want'"
        ERRORS=$((ERRORS + 1))
      fi
    done
  fi

  rm -rf "$part_dir"
done

if [[ "$BASH3_FOUND" == "no" ]]; then
  echo "NOTE: no bash 3.x interpreter on this machine; Gate 1 is the binding check here."
fi

if [[ $ERRORS -eq 0 ]]; then
  exit 0
else
  echo "FAIL: $ERRORS bash3_compat test(s) failed"
  exit 1
fi
