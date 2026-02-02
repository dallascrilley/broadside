#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)"
TMP_DIR="$(mktemp -d)"
BIN_DIR="$TMP_DIR/bin"
TMUX_LOG="$TMP_DIR/tmux.log"
PROJECT_DIR="$TMP_DIR/project"

mkdir -p "$BIN_DIR" "$PROJECT_DIR"

cat > "$BIN_DIR/tmux" <<'TMUX'
#!/bin/bash
echo "tmux $*" >> "$TMUX_LOG"
case "$1" in
  new-session)
    exit 0
    ;;
  split-window)
    exit 0
    ;;
  select-layout|setw|kill-session)
    exit 0
    ;;
  list-panes)
    echo "%1"
    echo "%2"
    echo "%3"
    ;;
  send-keys)
    args=("$@")
    for ((i=0; i<${#args[@]}; i++)); do
      if [[ "${args[$i]}" == "bash" ]]; then
        script="${args[$((i+1))]}"
        bash "$script"
        break
      fi
    done
    ;;
  *)
    exit 0
    ;;
esac
TMUX
chmod +x "$BIN_DIR/tmux"

cat > "$BIN_DIR/jest" <<'JEST'
#!/bin/bash
if [[ "$1" == "--listTests" ]]; then
  for i in {1..10}; do
    echo "/tmp/project/test${i}.test.js"
  done
  exit 0
fi

output=""
count=0
args=("$@")
for ((i=0; i<${#args[@]}; i++)); do
  arg="${args[$i]}"
  if [[ "$arg" == "--outputFile" ]]; then
    output="${args[$((i+1))]}"
  fi
  if [[ "$arg" == *.test.js ]]; then
    count=$((count + 1))
  fi
done

if [[ -n "$output" ]]; then
  cat > "$output" <<EOF
{"numPassedTests":$count,"numFailedTests":0,"numTotalTests":$count}
EOF
fi
exit 0
JEST
chmod +x "$BIN_DIR/jest"

export PATH="$BIN_DIR:$PATH"
export TMUX_LOG
export HOME="$TMP_DIR/home"
mkdir -p "$HOME"

# shellcheck source=../lib/common.sh
source "$ROOT_DIR/lib/common.sh"
# shellcheck source=../commands/test.sh
source "$ROOT_DIR/commands/test.sh"

cmd_test --runner jest --max 3 --dir "$PROJECT_DIR" --no-attach >/dev/null

RUN_DIR="$(cat "$HOME/.config/tmux-wizard/last-test-run")"
if [[ ! -f "$RUN_DIR/aggregate.json" ]]; then
  echo "FAIL: aggregate.json not created"
  exit 1
fi

jq -e '.total == 10 and .failed == 0' "$RUN_DIR/aggregate.json" >/dev/null

rm -rf "$TMP_DIR"
