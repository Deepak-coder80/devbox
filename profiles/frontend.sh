#!/usr/bin/env bash
# =============================================================================
# DevBox — profiles/frontend.sh
# Tools for Frontend / Web developers.
# =============================================================================

set -euo pipefail

DEVBOX_LOG="$HOME/.config/devbox/install.log"
log()  { echo "[$(date '+%Y-%m-%d %H:%M:%S')] [INFO]  $*" | tee -a "$DEVBOX_LOG"; }
warn() { echo "[$(date '+%Y-%m-%d %H:%M:%S')] [WARN]  $*" | tee -a "$DEVBOX_LOG"; }

log "=== Profile: frontend ==="

# --- Runtimes ---
mise use --global node@lts
mise use --global bun@latest

# --- Global npm tools (from CodeArtifact) ---
npm install -g pnpm 2>>"$DEVBOX_LOG" || warn "pnpm install failed"
npm install -g prettier 2>>"$DEVBOX_LOG" || warn "prettier install failed"
npm install -g eslint 2>>"$DEVBOX_LOG" || warn "eslint install failed"
npm install -g @playwright/test 2>>"$DEVBOX_LOG" || warn "playwright install failed"

# --- Nix tools ---
NIX_TOOLS=(
  "chromium"        # For Playwright headless tests
  "imagemagick"     # Image processing
  "svgo"            # SVG optimiser
)

for tool in "${NIX_TOOLS[@]}"; do
  log "Installing $tool..."
  nix profile install "nixpkgs#$tool" 2>>"$DEVBOX_LOG" || warn "Failed: $tool"
done

log "=== Profile: frontend complete ==="