#!/usr/bin/env bash
# =============================================================================
# DevBox — security.sh
# ISO 27001 security controls for developer workstations.
# Runs after base.sh, before any profile module.
# No sudo required.
# =============================================================================

set -euo pipefail

DEVBOX_LOG="$HOME/.config/devbox/install.log"
DEVBOX_CONFIG_DIR="$HOME/.config/devbox"
DEVBOX_SECURITY_DIR="$DEVBOX_CONFIG_DIR/security"

log()  { echo "[$(date '+%Y-%m-%d %H:%M:%S')] [INFO]  $*" | tee -a "$DEVBOX_LOG"; }
warn() { echo "[$(date '+%Y-%m-%d %H:%M:%S')] [WARN]  $*" | tee -a "$DEVBOX_LOG"; }
fail() { echo "[$(date '+%Y-%m-%d %H:%M:%S')] [ERROR] $*" | tee -a "$DEVBOX_LOG"; exit 1; }

mkdir -p "$DEVBOX_SECURITY_DIR"

# =============================================================================
# CONTROL 1 — GPG Setup + Enforced Commit Signing
# ISO 27001 Annex A 8.24 — Use of cryptography
# =============================================================================

setup_gpg() {
  log "--- Control 1: GPG commit signing ---"

  # Ensure GPG dirs exist with correct permissions
  mkdir -p "$HOME/.gnupg"
  chmod 700 "$HOME/.gnupg"

  # Hardened GPG agent config
  cat > "$HOME/.gnupg/gpg-agent.conf" <<'GPG_AGENT'
# DevBox GPG agent config
default-cache-ttl 3600
max-cache-ttl 7200
pinentry-program /usr/bin/pinentry-curses
enable-ssh-support
GPG_AGENT

  # GPG config — enforce strong algorithms only
  cat > "$HOME/.gnupg/gpg.conf" <<'GPGCONF'
# DevBox GPG config — ISO 27001 compliant
use-agent
no-greeting
no-permission-warning

# Algorithm preferences — strong only
personal-cipher-preferences AES256 AES192 AES
personal-digest-preferences SHA512 SHA384 SHA256
personal-compress-preferences ZLIB BZIP2 ZIP Uncompressed
default-preference-list SHA512 SHA384 SHA256 AES256 AES192 AES ZLIB BZIP2 ZIP Uncompressed

cert-digest-algo SHA512
s2k-digest-algo SHA512
s2k-cipher-algo AES256

# Key hygiene
keyid-format 0xlong
with-fingerprint
list-options show-uid-validity
verify-options show-uid-validity

# Reject weak keys
require-cross-certification
GPGCONF

  chmod 600 "$HOME/.gnupg/gpg.conf"
  chmod 600 "$HOME/.gnupg/gpg-agent.conf"

  # Check if a GPG signing key already exists
  local signing_key
  signing_key=$(git config --global user.signingkey 2>/dev/null || true)

  if [[ -z "$signing_key" ]]; then
    warn "No GPG signing key configured."
    warn "Generate one with: gpg --full-generate-key"
    warn "Then run: git config --global user.signingkey <YOUR_KEY_ID>"
    warn "And:      gpg --export --armor <YOUR_KEY_ID> | curl -X POST <your-keyserver>"

    # Write a helper script for the developer
    cat > "$HOME/.local/bin/devbox-setup-gpg" <<'GPGHELPER'
#!/usr/bin/env bash
# DevBox GPG key setup helper
set -euo pipefail

echo "=== DevBox: GPG Key Setup ==="
echo ""
echo "Step 1: Generate your key"
echo "  gpg --full-generate-key"
echo "  Choose: RSA and RSA, 4096 bits, 2 years expiry"
echo ""
echo "Step 2: Get your key ID"
echo "  gpg --list-secret-keys --keyid-format LONG"
echo "  Copy the key ID after 'rsa4096/'"
echo ""
echo "Step 3: Configure git"
echo "  git config --global user.signingkey <YOUR_KEY_ID>"
echo ""
echo "Step 4: Export public key to IT"
echo "  gpg --export --armor <YOUR_KEY_ID>"
echo "  Send this to your IT/security team for the company keyserver"
echo ""
echo "Step 5: Verify signing works"
echo "  echo 'test' | gpg --clearsign"
GPGHELPER
    chmod +x "$HOME/.local/bin/devbox-setup-gpg"

    log "GPG helper written to ~/.local/bin/devbox-setup-gpg"
  else
    log "GPG signing key found: $signing_key"
  fi

  # Enforce signed commits in git — no exceptions
  git config --global commit.gpgsign true
  git config --global tag.gpgsign true
  git config --global gpg.program gpg

  # Start gpg-agent if not running
  gpg-connect-agent /bye 2>/dev/null || gpg-agent --daemon 2>/dev/null || warn "Could not start gpg-agent — start manually"

  log "GPG commit signing enforced"
}

# =============================================================================
# CONTROL 2 — SSH Key Policy
# ISO 27001 Annex A 8.20 — Networks security, 8.24 — Cryptography
# Enforce ed25519 only. Block RSA generation shortcuts.
# =============================================================================

setup_ssh_policy() {
  log "--- Control 2: SSH key policy ---"

  mkdir -p "$HOME/.ssh"
  chmod 700 "$HOME/.ssh"

  # SSH client config — enforce strong ciphers and key types
  local ssh_config="$HOME/.ssh/config"

  if [[ ! -f "$ssh_config" ]]; then
    touch "$ssh_config"
  fi

  # Prepend DevBox security config (idempotent check)
  if ! grep -q 'DevBox SSH Policy' "$ssh_config" 2>/dev/null; then
    local tmp_config
    tmp_config=$(mktemp)

    cat > "$tmp_config" <<'SSHCONF'
# =============================================================================
# DevBox SSH Policy — ISO 27001 compliant
# Do not edit this section manually.
# =============================================================================

Host *
  # Strong algorithms only
  HostKeyAlgorithms ssh-ed25519,ecdsa-sha2-nistp521,ecdsa-sha2-nistp384,rsa-sha2-512,rsa-sha2-256
  KexAlgorithms curve25519-sha256,curve25519-sha256@libssh.org,diffie-hellman-group16-sha512,diffie-hellman-group18-sha512
  Ciphers chacha20-poly1305@openssh.com,aes256-gcm@openssh.com,aes128-gcm@openssh.com
  MACs hmac-sha2-512-etm@openssh.com,hmac-sha2-256-etm@openssh.com

  # Security hardening
  PasswordAuthentication no
  ChallengeResponseAuthentication no
  ForwardAgent no
  ForwardX11 no
  ServerAliveInterval 60
  ServerAliveCountMax 3

# =============================================================================
# END DevBox SSH Policy
# =============================================================================

SSHCONF

    # Append existing config after our header
    cat "$ssh_config" >> "$tmp_config" 2>/dev/null || true
    mv "$tmp_config" "$ssh_config"
    chmod 600 "$ssh_config"
  fi

  # Check for existing SSH key — warn if none or if RSA used
  if ls "$HOME/.ssh/"*.pub 2>/dev/null | head -1 | grep -q "rsa"; then
    warn "RSA SSH key detected. ed25519 is required per company policy."
    warn "Generate a new key: ssh-keygen -t ed25519 -C \"\$(git config user.email)\""
  fi

  if ! ls "$HOME/.ssh/"*.pub 2>/dev/null | grep -q "ed25519"; then
    warn "No ed25519 SSH key found."
    log "Run this to generate one: ssh-keygen -t ed25519 -C \"\$(git config user.email)\""
  fi

  log "SSH policy applied"
}

# =============================================================================
# CONTROL 3 — Git Security Hooks
# Prevents secrets and credentials from being committed.
# ISO 27001 Annex A 8.25 — Secure development lifecycle
# =============================================================================

setup_git_hooks() {
  log "--- Control 3: Git security hooks ---"

  local hooks_dir="$HOME/.config/git/hooks"
  mkdir -p "$hooks_dir"

  # Set global git hooks dir
  git config --global core.hooksPath "$hooks_dir"

  # Pre-commit hook: block secrets, enforce signed commits, block personal remotes
  cat > "$hooks_dir/pre-commit" <<'PRECOMMIT'
#!/usr/bin/env bash
# DevBox pre-commit security hook
# ISO 27001 — Annex A 8.25

set -euo pipefail

ERRORS=0

# ---- Check 1: Block hardcoded secrets ----
SECRET_PATTERNS=(
  'AKIA[0-9A-Z]{16}'                          # AWS Access Key
  'aws_secret_access_key\s*=\s*[^$]'          # AWS Secret
  'password\s*=\s*["\x27][^"$\x27]'           # Hardcoded password
  'secret\s*=\s*["\x27][^"$\x27]'             # Generic secret
  'api_key\s*=\s*["\x27][^"$\x27]'            # API key
  'private_key\s*=\s*["\x27][^"$\x27]'        # Private key inline
  '-----BEGIN (RSA|EC|OPENSSH) PRIVATE KEY-----'  # Private key file
  'ghp_[0-9a-zA-Z]{36}'                       # GitHub PAT
  'glpat-[0-9a-zA-Z\-]{20}'                   # GitLab PAT
)

STAGED_FILES=$(git diff --cached --name-only 2>/dev/null || true)

for file in $STAGED_FILES; do
  [[ ! -f "$file" ]] && continue

  for pattern in "${SECRET_PATTERNS[@]}"; do
    if grep -qEi "$pattern" "$file" 2>/dev/null; then
      echo "[DEVBOX] BLOCKED: Possible secret in $file (pattern: $pattern)"
      ERRORS=$((ERRORS + 1))
    fi
  done
done

# ---- Check 2: Block .env files with real values ----
for file in $STAGED_FILES; do
  if [[ "$file" == ".env" ]] || [[ "$file" == *"/.env" ]]; then
    if grep -v '^\s*#' "$file" 2>/dev/null | grep -qv '^\s*$'; then
      echo "[DEVBOX] BLOCKED: .env file with content staged — use .env.example instead"
      ERRORS=$((ERRORS + 1))
    fi
  fi
done

# ---- Check 3: Warn on large files ----
for file in $STAGED_FILES; do
  [[ ! -f "$file" ]] && continue
  local_size=$(stat -c%s "$file" 2>/dev/null || stat -f%z "$file" 2>/dev/null || echo 0)
  if [[ "$local_size" -gt 5242880 ]]; then  # 5MB
    echo "[DEVBOX] WARNING: Large file staged: $file ($local_size bytes) — consider Git LFS"
  fi
done

if [[ "$ERRORS" -gt 0 ]]; then
  echo ""
  echo "[DEVBOX] Commit blocked: $ERRORS security issue(s) found."
  echo "[DEVBOX] Fix the issues above before committing."
  echo "[DEVBOX] If this is a false positive, contact your security team."
  exit 1
fi

exit 0
PRECOMMIT

  # Commit-msg hook: enforce conventional commits format (auditable history)
  cat > "$hooks_dir/commit-msg" <<'COMMITMSG'
#!/usr/bin/env bash
# DevBox commit-msg hook
# Enforces conventional commits for auditable change history

COMMIT_MSG_FILE="$1"
COMMIT_MSG=$(cat "$COMMIT_MSG_FILE")

# Conventional commits pattern
PATTERN='^(feat|fix|docs|style|refactor|test|chore|perf|ci|build|revert)(\(.+\))?: .{1,100}'

if ! echo "$COMMIT_MSG" | grep -qE "$PATTERN"; then
  echo ""
  echo "[DEVBOX] Commit message does not follow Conventional Commits format."
  echo "[DEVBOX] Required format: <type>(optional scope): <description>"
  echo ""
  echo "[DEVBOX] Types: feat, fix, docs, style, refactor, test, chore, perf, ci, build, revert"
  echo "[DEVBOX] Example: feat(auth): add OAuth2 login support"
  echo "[DEVBOX] Example: fix: resolve null pointer in user service"
  echo ""
  echo "[DEVBOX] Your message: $COMMIT_MSG"
  exit 1
fi
COMMITMSG

  # pre-push hook: block pushes to personal GitHub from work machine
  cat > "$hooks_dir/pre-push" <<'PREPUSH'
#!/usr/bin/env bash
# DevBox pre-push hook
# Blocks pushes to personal GitHub accounts

REMOTE_URL=$(git remote get-url origin 2>/dev/null || echo "")

# Block personal GitHub accounts — only company org allowed
COMPANY_ORG="${DEVBOX_COMPANY_GITHUB_ORG:-}"

if [[ "$REMOTE_URL" == *"github.com"* ]] && [[ -n "$COMPANY_ORG" ]]; then
  if ! echo "$REMOTE_URL" | grep -q "$COMPANY_ORG"; then
    echo "[DEVBOX] BLOCKED: Push to non-company GitHub org detected."
    echo "[DEVBOX] Remote: $REMOTE_URL"
    echo "[DEVBOX] Only pushes to github.com/$COMPANY_ORG/* are allowed."
    exit 1
  fi
fi

exit 0
PREPUSH

  chmod +x "$hooks_dir/pre-commit"
  chmod +x "$hooks_dir/commit-msg"
  chmod +x "$hooks_dir/pre-push"

  log "Git hooks installed at $hooks_dir"
}

# =============================================================================
# CONTROL 4 — Local Audit Logging
# ISO 27001 Annex A 8.15 — Logging
# Logs developer activity to local file (forward to SIEM when ready)
# =============================================================================

setup_audit_logging() {
  log "--- Control 4: Audit logging ---"

  local audit_dir="$HOME/.config/devbox/audit"
  mkdir -p "$audit_dir"
  chmod 700 "$audit_dir"

  local audit_log="$audit_dir/activity.log"

  # Bash audit via PROMPT_COMMAND — logs every command to audit log
  local devbox_bashrc="$HOME/.config/devbox/devbox.bashrc"

  if ! grep -q 'devbox_audit' "$devbox_bashrc" 2>/dev/null; then
    cat >> "$devbox_bashrc" <<AUDIT

# =============================================================================
# DevBox Audit Logging — ISO 27001 Annex A 8.15
# =============================================================================

DEVBOX_AUDIT_LOG="\$HOME/.config/devbox/audit/activity.log"

devbox_audit_command() {
  local exit_code=\$?
  local cmd
  cmd=\$(history 1 | sed 's/^[ ]*[0-9]*[ ]*//')
  # Skip empty commands and the audit command itself
  [[ -z "\$cmd" ]] && return
  [[ "\$cmd" == "devbox_audit_command" ]] && return

  echo "\$(date -u +%Y-%m-%dT%H:%M:%SZ) | user=\$(whoami) | host=\$(hostname) | dir=\$(pwd) | exit=\$exit_code | cmd=\$cmd" >> "\$DEVBOX_AUDIT_LOG" 2>/dev/null || true
}

PROMPT_COMMAND="devbox_audit_command\${PROMPT_COMMAND:+;\$PROMPT_COMMAND}"

AUDIT
  fi

  # Rotate audit logs older than 90 days (ISO 27001 requires defined retention)
  find "$audit_dir" -name "*.log" -mtime +90 -exec gzip {} \; 2>/dev/null || true

  log "Audit logging configured at $audit_log"
  log "Retention: 90 days active, compressed after"
}

# =============================================================================
# CONTROL 5 — Secrets Management Guidance
# No secrets manager selected yet — enforce safe patterns now.
# ISO 27001 Annex A 8.12 — Data leakage prevention
# =============================================================================

setup_secrets_guidance() {
  log "--- Control 5: Secrets hygiene ---"

  # Create a .gitignore_global that blocks common secret files
  local global_gitignore="$HOME/.config/git/ignore"
  mkdir -p "$(dirname "$global_gitignore")"

  cat > "$global_gitignore" <<'GITIGNORE'
# DevBox global gitignore — ISO 27001 Annex A 8.12
# Blocks common secret and credential files from being committed

# Environment files
.env
.env.local
.env.*.local
.env.production
.env.staging

# Credential files
*.pem
*.key
*.p12
*.pfx
*.crt
*.cer
*_rsa
*_dsa
*_ed25519
*_ecdsa

# AWS credentials
.aws/credentials
.aws/config

# Cloud provider configs
.azure/
.gcloud/

# IDE secrets
.vscode/settings.json.bak
*.code-workspace

# Secret management
.vault-token
.envrc.secret
secrets.yaml
secrets.yml
secrets.json

# macOS
.DS_Store
.AppleDouble

# Terraform state (can contain secrets)
*.tfstate
*.tfstate.backup
.terraform/

# Ansible vault
vault_pass.txt
GITIGNORE

  git config --global core.excludesFile "$global_gitignore"

  # Write a secrets policy reminder shown on shell startup
  local policy_reminder="$DEVBOX_SECURITY_DIR/secrets-policy.txt"
  cat > "$policy_reminder" <<'POLICY'
===============================================================
DevBox Secrets Policy — ISO 27001 Annex A 8.12
===============================================================

NEVER put secrets in:
  - Source code or config files
  - .env files committed to git
  - Shell history (prefix command with a space to skip history)
  - Slack, email, Jira comments

ALWAYS use:
  - AWS CodeArtifact / Secrets Manager for app secrets
  - GPG-encrypted files with sops for config secrets
  - SSH keys for service auth
  - Environment variables injected at runtime (CI/CD)

To encrypt a secret file with sops:
  sops --encrypt --age <recipient-key> secrets.yaml > secrets.enc.yaml

Contact security@yourcompany.com to report a suspected leak.
===============================================================
POLICY

  # Show policy reminder on first login each day
  local devbox_bashrc="$HOME/.config/devbox/devbox.bashrc"
  if ! grep -q 'secrets-policy' "$devbox_bashrc" 2>/dev/null; then
    cat >> "$devbox_bashrc" <<'REMINDER'

# Show secrets policy reminder once per day
_DEVBOX_POLICY_STAMP="$HOME/.config/devbox/security/.policy_shown"
if [[ ! -f "$_DEVBOX_POLICY_STAMP" ]] || [[ $(date +%Y%m%d) != $(cat "$_DEVBOX_POLICY_STAMP" 2>/dev/null) ]]; then
  cat "$HOME/.config/devbox/security/secrets-policy.txt" 2>/dev/null || true
  date +%Y%m%d > "$_DEVBOX_POLICY_STAMP"
fi
REMINDER
  fi

  log "Secrets hygiene controls applied"
}

# =============================================================================
# CONTROL 6 — AWS CodeArtifact Auth
# Tokens expire every 12 hours — auto-refresh on shell startup.
# ISO 27001 Annex A 8.3 — Information access restriction
# =============================================================================

setup_codeartifact_auth() {
  log "--- Control 6: AWS CodeArtifact auth ---"

  # These are placeholders — replace with your actual values
  local CA_DOMAIN="${DEVBOX_CA_DOMAIN:-your-domain}"
  local CA_DOMAIN_OWNER="${DEVBOX_CA_DOMAIN_OWNER:-123456789012}"
  local CA_REGION="${DEVBOX_CA_REGION:-us-east-1}"
  local CA_REPO="${DEVBOX_CA_REPO:-your-repo}"

  local devbox_bashrc="$HOME/.config/devbox/devbox.bashrc"

  if ! grep -q 'codeartifact_auth' "$devbox_bashrc" 2>/dev/null; then
    cat >> "$devbox_bashrc" <<CAAUTH

# =============================================================================
# DevBox — AWS CodeArtifact token refresh
# Token expires every 12h — auto-refreshed on shell start
# =============================================================================

devbox_codeartifact_auth() {
  # Skip if AWS CLI not configured
  if ! command -v aws &>/dev/null; then return; fi
  if ! aws sts get-caller-identity &>/dev/null 2>&1; then return; fi

  local token_file="\$HOME/.config/devbox/security/.ca_token"
  local token_age=99999

  if [[ -f "\$token_file" ]]; then
    token_age=\$(( \$(date +%s) - \$(stat -c %Y "\$token_file" 2>/dev/null || echo 0) ))
  fi

  # Refresh if token is older than 11 hours
  if [[ \$token_age -gt 39600 ]]; then
    local token
    token=\$(aws codeartifact get-authorization-token \
      --domain "$CA_DOMAIN" \
      --domain-owner "$CA_DOMAIN_OWNER" \
      --region "$CA_REGION" \
      --query authorizationToken \
      --output text 2>/dev/null) || return

    echo "\$token" > "\$token_file"
    chmod 600 "\$token_file"

    # Configure pip
    local ca_url="https://aws:\${token}@${CA_DOMAIN}-${CA_DOMAIN_OWNER}.d.codeartifact.${CA_REGION}.amazonaws.com/pypi/${CA_REPO}/simple/"
    pip config set global.index-url "\$ca_url" 2>/dev/null || true

    # Configure npm
    local npm_url="https://${CA_DOMAIN}-${CA_DOMAIN_OWNER}.d.codeartifact.${CA_REGION}.amazonaws.com/npm/${CA_REPO}/"
    npm config set registry "\$npm_url" 2>/dev/null || true
    npm config set "//${CA_DOMAIN}-${CA_DOMAIN_OWNER}.d.codeartifact.${CA_REGION}.amazonaws.com/npm/${CA_REPO}/:_authToken" "\$token" 2>/dev/null || true
  fi
}

# Run on every shell start
devbox_codeartifact_auth

CAAUTH
  fi

  log "AWS CodeArtifact auth configured"
  log "Set DEVBOX_CA_DOMAIN, DEVBOX_CA_DOMAIN_OWNER, DEVBOX_CA_REGION, DEVBOX_CA_REPO before running"
}

# =============================================================================
# CONTROL 7 — Security Baseline Verification
# Runs at end — reports pass/fail for each control.
# Output saved to audit log for ISO 27001 evidence.
# =============================================================================

verify_security_baseline() {
  log "--- Control 7: Baseline verification ---"

  local report_file="$DEVBOX_SECURITY_DIR/baseline-report.txt"
  local pass=0
  local fail=0

  check() {
    local label="$1"
    local result="$2"
    if [[ "$result" == "pass" ]]; then
      echo "  [PASS] $label" | tee -a "$report_file"
      pass=$((pass + 1))
    else
      echo "  [FAIL] $label" | tee -a "$report_file"
      fail=$((fail + 1))
    fi
  }

  echo "DevBox Security Baseline Report" > "$report_file"
  echo "Generated: $(date -u +%Y-%m-%dT%H:%M:%SZ)" >> "$report_file"
  echo "Host: $(hostname) | User: $(whoami)" >> "$report_file"
  echo "---" >> "$report_file"

  # GPG signing enabled
  [[ "$(git config --global commit.gpgsign)" == "true" ]] \
    && check "GPG commit signing enabled" "pass" \
    || check "GPG commit signing enabled" "fail"

  # GPG key exists
  gpg --list-secret-keys 2>/dev/null | grep -q "sec" \
    && check "GPG secret key present" "pass" \
    || check "GPG secret key present (run devbox-setup-gpg)" "fail"

  # SSH config hardened
  grep -q "PasswordAuthentication no" "$HOME/.ssh/config" 2>/dev/null \
    && check "SSH password auth disabled" "pass" \
    || check "SSH password auth disabled" "fail"

  # No ed25519 key warning
  ls "$HOME/.ssh/"*_ed25519.pub 2>/dev/null | grep -q "ed25519" \
    && check "ed25519 SSH key present" "pass" \
    || check "ed25519 SSH key present" "fail"

  # Pre-commit hook installed
  [[ -x "$HOME/.config/git/hooks/pre-commit" ]] \
    && check "Pre-commit security hook installed" "pass" \
    || check "Pre-commit security hook installed" "fail"

  # Global gitignore set
  git config --global core.excludesFile | grep -q "ignore" \
    && check "Global gitignore configured" "pass" \
    || check "Global gitignore configured" "fail"

  # Audit logging configured
  grep -q "devbox_audit" "$HOME/.config/devbox/devbox.bashrc" 2>/dev/null \
    && check "Shell audit logging enabled" "pass" \
    || check "Shell audit logging enabled" "fail"

  # umask correct
  grep -q "umask 027" "$HOME/.config/devbox/devbox.bashrc" 2>/dev/null \
    && check "umask 027 set" "pass" \
    || check "umask 027 set" "fail"

  echo "---" >> "$report_file"
  echo "Result: $pass passed, $fail failed" >> "$report_file"

  log "Baseline: $pass passed, $fail failed — report at $report_file"

  if [[ "$fail" -gt 0 ]]; then
    warn "$fail control(s) failed. Review $report_file and remediate before submitting for audit."
  fi
}

# =============================================================================
# Main
# =============================================================================

main() {
  log "=== security.sh started ==="

  setup_gpg
  setup_ssh_policy
  setup_git_hooks
  setup_audit_logging
  setup_secrets_guidance
  setup_codeartifact_auth
  verify_security_baseline

  log "=== security.sh complete ==="
}

main "$@"