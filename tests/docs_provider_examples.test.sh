#!/bin/bash
# The docs promise a provider CLI exists at a given URL. A cold user clicking a
# 404 is a real onboarding failure, and it has happened twice now
# (github.com/opencode/cli, then github.com/google/gemini-cli).
#
# DESIGN: hermetic allowlist, no network. The suite must pass offline and in CI
# without egress, so this test does not resolve URLs. Instead it extracts EVERY
# github.com URL from the docs and requires each one to appear in the
# hand-maintained allowlist below. Adding or changing a provider link therefore
# fails this test until someone verifies the new URL and records it here, which
# is the conscious update step that a literal per-URL blocklist never forced.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)"
FAILED=0

# Every github.com URL allowed to appear in README.md / QUICKSTART.md.
# Each was verified to return HTTP 200 on the date noted. Re-verify with:
#   curl -sS -o /dev/null -w '%{http_code} %{url_effective}\n' -L <url>
# Verified 2026-08-11:
ALLOWED_URLS=(
  "https://github.com/tmux/tmux"                  # 200
  "https://github.com/openai/codex"               # 200
  "https://github.com/google-gemini/gemini-cli"   # 200
  "https://github.com/anomalyco/opencode"         # 200
  "https://github.com/dallascrilley/broadside.git" # this repo's clone URL
)

# URLs known dead. Listed only so the failure message can name the replacement
# instead of saying "unknown URL".
KNOWN_DEAD=(
  "https://github.com/opencode/cli|https://github.com/anomalyco/opencode"
  "https://github.com/google/gemini-cli|https://github.com/google-gemini/gemini-cli"
)

is_allowed() {
  local candidate=$1 allowed
  for allowed in "${ALLOWED_URLS[@]}"; do
    [[ "$candidate" == "$allowed" ]] && return 0
  done
  return 1
}

dead_replacement() {
  local candidate=$1 entry
  for entry in "${KNOWN_DEAD[@]}"; do
    if [[ "$candidate" == "${entry%%|*}" ]]; then
      echo "${entry##*|}"
      return 0
    fi
  done
  return 1
}

# --- Provider flags are documented at all ---
for flag in --codex --gemini --opencode; do
  for doc in README.md QUICKSTART.md; do
    if ! grep -q -- "$flag" "$ROOT_DIR/$doc"; then
      echo "FAIL: $doc does not document $flag"
      FAILED=1
    fi
  done
done

# --- Every documented github.com URL is on the allowlist ---
urls_seen=0
while IFS= read -r url; do
  [[ -n "$url" ]] || continue
  urls_seen=$((urls_seen + 1))
  if is_allowed "$url"; then
    continue
  fi
  if replacement=$(dead_replacement "$url"); then
    echo "FAIL: docs link the dead URL $url (use $replacement)"
  else
    echo "FAIL: docs link $url, which is not on the verified allowlist in $(basename "$0")."
    echo "      Verify it returns 200, then add it to ALLOWED_URLS with the date."
  fi
  FAILED=1
done < <(grep -oh "https://github\.com/[A-Za-z0-9_.@:/~-]*" "$ROOT_DIR/README.md" "$ROOT_DIR/QUICKSTART.md" | sort -u)

if [[ $urls_seen -eq 0 ]]; then
  echo "FAIL: extracted no github.com URLs from the docs - the extractor is broken"
  FAILED=1
fi

# --- Each provider in the Requirements list still carries a link ---
# Guards against a provider being documented as a flag but losing its URL.
for provider_link in \
  "Codex CLI](https://github.com/openai/codex" \
  "Gemini CLI](https://github.com/google-gemini/gemini-cli" \
  "OpenCode CLI](https://github.com/anomalyco/opencode"; do
  if ! grep -qF -- "$provider_link" "$ROOT_DIR/README.md"; then
    echo "FAIL: README.md is missing the Requirements entry '$provider_link'"
    FAILED=1
  fi
done

if [[ $FAILED -eq 0 ]]; then
  echo "PASS: $urls_seen documented github.com URLs, all on the verified allowlist"
  exit 0
fi
exit 1
