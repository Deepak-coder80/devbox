#!/usr/bin/env bash
# =============================================================================
# DevBox — modules/registry.sh
# Points all package managers to AWS CodeArtifact.
# Run this before any package installs.
#
# Required env vars (set in your CI or machine provisioning):
#   DEVBOX_CA_DOMAIN        — CodeArtifact domain name
#   DEVBOX_CA_DOMAIN_OWNER  — AWS account ID
#   DEVBOX_CA_REGION        — AWS region (e.g. us-east-1)
#   DEVBOX_CA_REPO          — Repository name
# =============================================================================

set -euo pipefail

DEVBOX_LOG="$HOME/.config/devbox/install.log"
log()  { echo "[$(date '+%Y-%m-%d %H:%M:%S')] [INFO]  $*" | tee -a "$DEVBOX_LOG"; }
warn() { echo "[$(date '+%Y-%m-%d %H:%M:%S')] [WARN]  $*" | tee -a "$DEVBOX_LOG"; }
fail() { echo "[$(date '+%Y-%m-%d %H:%M:%S')] [ERROR] $*" | tee -a "$DEVBOX_LOG"; exit 1; }

log "=== Registry: AWS CodeArtifact ==="

# --- Validate required vars ---
CA_DOMAIN="${DEVBOX_CA_DOMAIN:-}"
CA_OWNER="${DEVBOX_CA_DOMAIN_OWNER:-}"
CA_REGION="${DEVBOX_CA_REGION:-us-east-1}"
CA_REPO="${DEVBOX_CA_REPO:-}"

if [[ -z "$CA_DOMAIN" || -z "$CA_OWNER" || -z "$CA_REPO" ]]; then
  warn "DEVBOX_CA_DOMAIN, DEVBOX_CA_DOMAIN_OWNER, DEVBOX_CA_REPO not set."
  warn "Skipping CodeArtifact registry config — packages will pull from public internet."
  warn "Set these vars and re-run to enforce private registry."
  return 0
fi

# --- Get auth token ---
log "Fetching CodeArtifact auth token..."

if ! command -v aws &>/dev/null; then
  warn "AWS CLI not installed yet — will configure registry after base tools are installed"
  return 0
fi

if ! aws sts get-caller-identity &>/dev/null 2>&1; then
  warn "AWS not authenticated — skipping CodeArtifact registry config"
  warn "Run 'aws configure' or set AWS_PROFILE and re-run devbox"
  return 0
fi

CA_TOKEN=$(aws codeartifact get-authorization-token \
  --domain "$CA_DOMAIN" \
  --domain-owner "$CA_OWNER" \
  --region "$CA_REGION" \
  --query authorizationToken \
  --output text 2>>"$DEVBOX_LOG") || fail "Failed to get CodeArtifact token"

CA_BASE_URL="${CA_DOMAIN}-${CA_OWNER}.d.codeartifact.${CA_REGION}.amazonaws.com"

# --- npm ---
NPM_REGISTRY="https://${CA_BASE_URL}/npm/${CA_REPO}/"
log "Configuring npm → $NPM_REGISTRY"
npm config set registry "$NPM_REGISTRY"
npm config set "//${CA_BASE_URL}/npm/${CA_REPO}/:_authToken" "$CA_TOKEN"
npm config set "//${CA_BASE_URL}/npm/${CA_REPO}/:always-auth" true

# --- pip ---
PIP_REGISTRY="https://aws:${CA_TOKEN}@${CA_BASE_URL}/pypi/${CA_REPO}/simple/"
log "Configuring pip → https://${CA_BASE_URL}/pypi/${CA_REPO}/simple/"
mkdir -p "$HOME/.config/pip"
cat > "$HOME/.config/pip/pip.conf" <<PIPCONF
[global]
index-url = ${PIP_REGISTRY}
trusted-host = ${CA_BASE_URL}
PIPCONF

# --- Nix (via nix.conf substituters — points to your Nix cache if you have one) ---
# If you have a Nix binary cache in S3/CloudFront, set DEVBOX_NIX_CACHE_URL
if [[ -n "${DEVBOX_NIX_CACHE_URL:-}" ]]; then
  log "Configuring Nix binary cache → $DEVBOX_NIX_CACHE_URL"
  mkdir -p "$HOME/.config/nix"
  cat >> "$HOME/.config/nix/nix.conf" <<NIXCONF
substituters = ${DEVBOX_NIX_CACHE_URL} https://cache.nixos.org
trusted-public-keys = cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY=
NIXCONF
fi

# --- Store token for shell refresh (security.sh sets up auto-refresh) ---
mkdir -p "$HOME/.config/devbox/security"
echo "$CA_TOKEN" > "$HOME/.config/devbox/security/.ca_token"
chmod 600 "$HOME/.config/devbox/security/.ca_token"

log "Registry config complete — token valid for 12 hours"
log "=== Registry setup complete ==="