#!/bin/bash
# Launch tmux with a pane for each directory in CWD
# Usage: tmux-dirs.sh [--no-sync] [directory]

SYNC=true
TARGET_DIR="."

for arg in "$@"; do
  case $arg in
    --no-sync|-n) SYNC=false ;;
    *) TARGET_DIR="$arg" ;;
  esac
done
cd "$TARGET_DIR" || exit 1

# Get directories
dirs=($(find . -maxdepth 1 -type d ! -name '.' ! -name '.*' | sort))

if [ ${#dirs[@]} -eq 0 ]; then
  echo "No directories found in $TARGET_DIR"
  exit 1
fi

# Limit to 6 panes max
MAX_PANES=6
if [ ${#dirs[@]} -gt $MAX_PANES ]; then
  echo "Found ${#dirs[@]} directories, limiting to $MAX_PANES"
  dirs=("${dirs[@]:0:$MAX_PANES}")
fi

SESSION_NAME="dirs-$(basename "$(pwd)")"

# Kill existing session if present
tmux kill-session -t "$SESSION_NAME" 2>/dev/null

# Create session with first directory
first_dir="${dirs[0]}"
tmux new-session -d -s "$SESSION_NAME" -c "$TARGET_DIR/$first_dir"

# Add panes for remaining directories
for ((i=1; i<${#dirs[@]}; i++)); do
  tmux split-window -t "$SESSION_NAME" -c "$TARGET_DIR/${dirs[$i]}"
  tmux select-layout -t "$SESSION_NAME" tiled
done

# Final layout adjustment
tmux select-layout -t "$SESSION_NAME" tiled

# Enable sync by default
if $SYNC; then
  tmux setw -t "$SESSION_NAME" synchronize-panes on
fi

echo "Created session '$SESSION_NAME' with ${#dirs[@]} panes"
echo "Sync: $( $SYNC && echo 'ON' || echo 'OFF' )"
echo ""
echo "Attach with:  tmux attach -t $SESSION_NAME"
echo ""
echo "To sync commands across all panes:"
echo "  1. Attach to session"
echo "  2. Press: Ctrl-b :setw synchronize-panes on"
echo "  3. Type commands - they run in ALL panes"
echo "  4. To disable: Ctrl-b :setw synchronize-panes off"

# Attach automatically
tmux attach -t "$SESSION_NAME"
