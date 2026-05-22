#!/usr/bin/env bash
# =============================================================================
# DevBox — profiles/backend.sh
# Tools for Backend / API developers.
# Installs: runtimes, DB clients, API tools, containers
# =============================================================================

set -euo pipefail

DEVBOX_LOG="$HOME/.config/devbox/install.log"
log()  { echo "[$(date '+%Y-%m-%d %H:%M:%S')] [INFO]  $*" | tee -a "$DEVBOX_LOG"; }
warn() { echo "[$(date '+%Y-%m-%d %H:%M:%S')] [WARN]  $*" | tee -a "$DEVBOX_LOG"; }

log "=== Profile: backend ==="

# --- Language runtimes via mise ---
log "Installing language runtimes..."
mise use --global node@lts
mise use --global python@3.12
mise use --global go@latest
mise use --global java@temurin-21

# --- Nix tools ---
NIX_TOOLS=(
  "docker-compose"
  "postgresql"      # psql client
  "redis"           # redis-cli
  "httpie"          # HTTP client (http command)
  "grpcurl"         # gRPC client
  "k6"              # Load testing
  "golangci-lint"   # Go linter
  "hadolint"        # Dockerfile linter
  "trivy"           # Container vulnerability scanner
  "lazydocker"      # Docker TUI
)

for tool in "${NIX_TOOLS[@]}"; do
  log "Installing $tool..."
  nix profile install "nixpkgs#$tool" 2>>"$DEVBOX_LOG" || warn "Failed: $tool"
done

# --- Python global tools via pip (from CodeArtifact) ---
pip install --quiet pipx 2>>"$DEVBOX_LOG" || warn "pipx install failed"
pipx install poetry 2>>"$DEVBOX_LOG" || warn "poetry install failed"
pipx install ruff  2>>"$DEVBOX_LOG" || warn "ruff install failed"

log "=== Profile: backend complete ==="