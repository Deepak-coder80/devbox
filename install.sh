#!/usr/bin/env bash
# =============================================================================
# DevBox — install.sh
# Entry point. Pipe directly from GitHub — no manual clone needed.
#
# Usage:
#   curl -fsSL https://raw.githubusercontent.com/Deepak-coder80/devbox/main/install.sh \
#     | bash -s -- --profile backend
#
# Profiles: backend | frontend | devops | ml
# =============================================================================

set -euo pipefail

# -----------------------------------------------------------------------------
# Config — update these before pushing to GitHub
# -----------------------------------------------------------------------------

DEVBOX_REPO="https://github.com/Deepak-coder80/devbox.git"
DEVBOX_VERSION="1.0.0"
DEVBOX_PROFILE=""

# -----------------------------------------------------------------------------
# Args
# -----------------------------------------------------------------------------

usage() {
  echo "Usage: bash install.sh --profile <backend|frontend|devops|ml>"
  echo ""
  echo "  --profile   Developer role (required)"
  echo "  --version   Print version and exit"
  echo "  --help      Show this help"
  exit 1
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --profile)  DEVBOX_PROFILE="$2"; shift 2 ;;
    --version)  echo "DevBox $DEVBOX_VERSION"; exit 0 ;;
    --help|-h)  usage ;;
    *)          echo "Unknown argument: $1"; usage ;;
  esac
done

if [[ -z "$DEVBOX_PROFILE" ]]; then
  echo "Error: --profile is required"
  usage
fi

VALID_PROFILES=("backend" "frontend" "devops" "ml")
if ! printf '%s\n' "${VALID_PROFILES[@]}" | grep -qx "$DEVBOX_PROFILE"; then
  echo "Error: Invalid profile '$DEVBOX_PROFILE'. Valid: ${VALID_PROFILES[*]}"
  exit 1
fi

export DEVBOX_PROFILE
export DEVBOX_VERSION

# -----------------------------------------------------------------------------
# Bootstrap logging
# -----------------------------------------------------------------------------

mkdir -p "$HOME/.config/devbox"
DEVBOX_LOG="$HOME/.config/devbox/install.log"

{
  echo ""
  echo "======================================================"
  echo "DevBox install started: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
  echo "Profile: $DEVBOX_PROFILE | Version: $DEVBOX_VERSION"
  echo "======================================================"
} >> "$DEVBOX_LOG"

log()  { echo "[$(date '+%Y-%m-%d %H:%M:%S')] [INFO]  $*" | tee -a "$DEVBOX_LOG"; }
fail() { echo "[$(date '+%Y-%m-%d %H:%M:%S')] [ERROR] $*" | tee -a "$DEVBOX_LOG"; exit 1; }

# -----------------------------------------------------------------------------
# Clone repo to a temp directory
# Always pulls latest from main — re-runs get the newest version automatically
# -----------------------------------------------------------------------------

DEVBOX_TMP=$(mktemp -d)

cleanup() {
  log "Cleaning up temp directory: $DEVBOX_TMP"
  rm -rf "$DEVBOX_TMP"
}

# Cleanup runs automatically on exit — success or failure
trap cleanup EXIT

log "Cloning DevBox repo to $DEVBOX_TMP..."

if ! command -v git &>/dev/null; then
  fail "git is not installed. Install it with: sudo apt-get install -y git"
fi

git clone --depth=1 "$DEVBOX_REPO" "$DEVBOX_TMP" 2>>"$DEVBOX_LOG" \
  || fail "Failed to clone $DEVBOX_REPO — check your network and repo URL"

log "Repo cloned successfully"

SCRIPT_DIR="$DEVBOX_TMP"

# -----------------------------------------------------------------------------
# Run modules in order
# -----------------------------------------------------------------------------

echo ""
echo "======================================================"
echo "  DevBox v$DEVBOX_VERSION"
echo "  Profile: $DEVBOX_PROFILE"
echo "  Log:     $DEVBOX_LOG"
echo "======================================================"
echo ""

log "[ 1/5 ] Configuring private registry..."
# shellcheck source=modules/registry.sh
source "$SCRIPT_DIR/modules/registry.sh"

log "[ 2/5 ] Running base setup..."
# shellcheck source=modules/base.sh
source "$SCRIPT_DIR/modules/base.sh"

log "[ 3/5 ] Applying ISO 27001 security controls..."
# shellcheck source=modules/security.sh
source "$SCRIPT_DIR/modules/security.sh"

log "[ 4/5 ] Loading role profile: $DEVBOX_PROFILE..."
source "$SCRIPT_DIR/profiles/$DEVBOX_PROFILE.sh"

log "[ 5/5 ] Configuring VS Code and GUI..."
# shellcheck source=modules/vscode.sh
source "$SCRIPT_DIR/modules/vscode.sh"
# shellcheck source=modules/gui.sh
source "$SCRIPT_DIR/modules/gui.sh"

# Cleanup happens automatically via trap EXIT

# -----------------------------------------------------------------------------
# Done
# -----------------------------------------------------------------------------

echo ""
echo "======================================================"
echo "  DevBox setup complete."
echo ""
echo "  Profile:  $DEVBOX_PROFILE"
echo "  Log:      $DEVBOX_LOG"
echo "  Baseline: $HOME/.config/devbox/security/baseline-report.txt"
echo ""
echo "  Next steps:"
echo "  1. Restart your shell:  exec bash"
echo "  2. Set up GPG key:      devbox-setup-gpg"
echo "  3. Set your git name:   git config --global user.name 'Your Name'"
echo "  4. Set your git email:  git config --global user.email 'you@company.com'"
echo "======================================================"
echo ""