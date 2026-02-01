#!/bin/bash
# Install tmux-wizard

set -e

INSTALL_DIR="${INSTALL_DIR:-$HOME/.local/bin}"
REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "Installing tmux-wizard..."
echo ""

# Check dependencies
echo "Checking dependencies..."

if ! command -v tmux &>/dev/null; then
  echo "❌ tmux not found. Install with: brew install tmux"
  exit 1
fi
echo "  ✓ tmux"

if ! command -v claude &>/dev/null; then
  echo "❌ Claude CLI not found. Install from: https://claude.ai/download"
  exit 1
fi
echo "  ✓ claude"

if ! command -v jq &>/dev/null; then
  echo "⚠️  jq not found (optional, for JSON output). Install with: brew install jq"
fi

# Create install directory
mkdir -p "$INSTALL_DIR"

# Create symlink
ln -sf "$REPO_DIR/wizard" "$INSTALL_DIR/wizard"

# Copy built-in recipes to config
RECIPES_DIR="$HOME/.config/tmux-wizard/recipes"
mkdir -p "$RECIPES_DIR"

for recipe in "$REPO_DIR/recipes"/*.yaml; do
  if [[ -f "$recipe" ]]; then
    name=$(basename "$recipe")
    if [[ ! -f "$RECIPES_DIR/$name" ]]; then
      cp "$recipe" "$RECIPES_DIR/$name"
      echo "  ✓ Installed recipe: ${name%.yaml}"
    fi
  fi
done

echo ""
echo "✓ Installed to: $INSTALL_DIR/wizard"
echo ""

# Install shell completions
echo "Shell completions available:"
echo "  bash: eval \"\$(wizard completion bash)\""
echo "  zsh:  eval \"\$(wizard completion zsh)\""
echo "  fish: wizard completion fish | source"
echo ""

# Check if install dir is in PATH
if [[ ":$PATH:" != *":$INSTALL_DIR:"* ]]; then
  echo "⚠️  $INSTALL_DIR is not in your PATH"
  echo ""
  echo "Add this to your shell config (~/.zshrc or ~/.bashrc):"
  echo ""
  echo "  export PATH=\"\$HOME/.local/bin:\$PATH\""
  echo ""
fi

echo "Quick start:"
echo ""
echo "  cd ~/projects"
echo "  wizard launch --model haiku"
echo "  wizard broadcast \"Check for README.md\""
echo ""
echo "Or run a built-in recipe:"
echo ""
echo "  wizard recipe list"
echo "  wizard recipe run readme-check"
echo ""
