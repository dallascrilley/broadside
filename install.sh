#!/bin/bash
# Install broadside

set -e

INSTALL_DIR="${INSTALL_DIR:-$HOME/.local/bin}"
REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "Installing broadside..."
echo ""

# Check dependencies
echo "Checking dependencies..."

if ! command -v tmux &>/dev/null; then
  echo "❌ tmux not found. Install with: brew install tmux"
  exit 1
fi
echo "  ✓ tmux"

has_provider=false
for cli in claude codex gemini opencode; do
  if command -v "$cli" &>/dev/null; then
    echo "  ✓ $cli"
    has_provider=true
  fi
done
if [[ "$has_provider" == "false" ]]; then
  echo "❌ No AI CLI found. Install at least one: claude, codex, gemini, or opencode"
  exit 1
fi

if ! command -v jq &>/dev/null; then
  echo "❌ jq not found. Install with: brew install jq"
  exit 1
fi
echo "  ✓ jq"

# Create install directory
mkdir -p "$INSTALL_DIR"

# Create symlink
ln -sf "$REPO_DIR/broadside" "$INSTALL_DIR/broadside"

# Copy built-in recipes to config
RECIPES_DIR="$HOME/.config/broadside/recipes"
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
echo "✓ Installed to: $INSTALL_DIR/broadside"
echo ""

# Install shell completions
echo "Shell completions available:"
echo "  bash: eval \"\$(broadside completion bash)\""
echo "  zsh:  eval \"\$(broadside completion zsh)\""
echo "  fish: broadside completion fish | source"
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
echo "  broadside launch --model haiku"
echo "  broadside broadcast \"Check for README.md\""
echo ""
echo "Or run a built-in recipe:"
echo ""
echo "  broadside recipe list"
echo "  broadside recipe run readme-check"
echo ""
