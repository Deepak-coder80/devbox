#!/usr/bin/env bash
# =============================================================================
# DevBox — profiles/ml.sh
# Tools for Data / ML engineers.
# =============================================================================

set -euo pipefail

DEVBOX_LOG="$HOME/.config/devbox/install.log"
log()  { echo "[$(date '+%Y-%m-%d %H:%M:%S')] [INFO]  $*" | tee -a "$DEVBOX_LOG"; }
warn() { echo "[$(date '+%Y-%m-%d %H:%M:%S')] [WARN]  $*" | tee -a "$DEVBOX_LOG"; }

log "=== Profile: ml ==="

# --- Python runtime ---
mise use --global python@3.12

# --- Nix tools ---
NIX_TOOLS=(
  "dvc"             # Data version control
  "rclone"          # Cloud storage sync (S3 datasets)
  "awscli2"
)

for tool in "${NIX_TOOLS[@]}"; do
  log "Installing $tool..."
  nix profile install "nixpkgs#$tool" 2>>"$DEVBOX_LOG" || warn "Failed: $tool"
done

# --- Python ML stack via pip (from CodeArtifact) ---
ML_PACKAGES=(
  "jupyterlab"
  "ipykernel"
  "numpy"
  "pandas"
  "scikit-learn"
  "matplotlib"
  "seaborn"
  "boto3"
  "mlflow"
  "ruff"
  "black"
)

log "Installing Python ML packages..."
pip install --quiet "${ML_PACKAGES[@]}" 2>>"$DEVBOX_LOG" || warn "Some ML packages failed — check CodeArtifact config"

log "=== Profile: ml complete ==="