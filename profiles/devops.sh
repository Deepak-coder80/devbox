#!/usr/bin/env bash
# =============================================================================
# DevBox — profiles/devops.sh
# Tools for DevOps / Infrastructure engineers.
# =============================================================================

set -euo pipefail

DEVBOX_LOG="$HOME/.config/devbox/install.log"
log()  { echo "[$(date '+%Y-%m-%d %H:%M:%S')] [INFO]  $*" | tee -a "$DEVBOX_LOG"; }
warn() { echo "[$(date '+%Y-%m-%d %H:%M:%S')] [WARN]  $*" | tee -a "$DEVBOX_LOG"; }

log "=== Profile: devops ==="

NIX_TOOLS=(
  "kubectl"
  "helm"
  "terraform"
  "terragrunt"
  "awscli2"
  "ansible"
  "k9s"             # Kubernetes TUI
  "kubectx"         # Switch k8s contexts fast
  "stern"           # Multi-pod log tailing
  "trivy"           # Vulnerability scanner
  "hadolint"        # Dockerfile linter
  "infracost"       # Terraform cost estimation
  "tflint"          # Terraform linter
  "packer"          # Image builder
  "vault"           # HashiCorp Vault CLI (future secrets manager)
  "lazydocker"
)

for tool in "${NIX_TOOLS[@]}"; do
  log "Installing $tool..."
  nix profile install "nixpkgs#$tool" 2>>"$DEVBOX_LOG" || warn "Failed: $tool"
done

# --- AWS CLI config skeleton ---
mkdir -p "$HOME/.aws"
if [[ ! -f "$HOME/.aws/config" ]]; then
  cat > "$HOME/.aws/config" <<'AWSCONF'
[default]
region = us-east-1
output = json
cli_pager =
AWSCONF
  chmod 600 "$HOME/.aws/config"
fi

log "=== Profile: devops complete ==="