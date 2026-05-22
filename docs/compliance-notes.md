# DevBox — Compliance Notes

**Framework:** ISO 27001:2022  
**Scope:** Developer workstation provisioning  
**Owner:** Platform / Security Engineering  
**Last reviewed:** <!-- update on each release -->

---

## Purpose

This document records which ISO 27001 controls DevBox addresses at the workstation level, which controls are handled elsewhere, and which have accepted risk or compensating controls. This document is evidence for your ISMS audit.

---

## Controls Implemented by DevBox

### A.8.3 — Information Access Restriction

**What DevBox does:**
- Routes all package installs through AWS CodeArtifact (private registry). Public npm, PyPI, and Docker Hub access is blocked at the package manager level.
- Sets `umask 027` — new files default to `640` (owner read/write, group read, others none).
- SSH config disables password authentication and enforces key-based auth only.

**Evidence:** `~/.config/devbox/security/baseline-report.txt` — check "umask 027 set" and "SSH password auth disabled".

---

### A.8.12 — Data Leakage Prevention

**What DevBox does:**
- Installs a global `.gitignore` blocking `.env`, `*.pem`, `*.key`, `*.p12`, `.aws/credentials`, `*.tfstate`, and other common secret file types from being committed.
- Pre-commit git hook scans staged files for AWS access keys, GitHub/GitLab PATs, hardcoded passwords, and private key blocks. Blocks the commit if found.
- Shell history excludes commands containing `secret`, `password`, `token`, `key`, `AWS_`, `GITHUB_`.
- VS Code telemetry disabled (`telemetry.telemetryLevel: off`) — no code or keystrokes sent to Microsoft.

**Evidence:** `~/.config/git/hooks/pre-commit` (installed), `~/.config/git/ignore` (installed).

---

### A.8.15 — Logging

**What DevBox does:**
- Every shell command is logged to `~/.config/devbox/audit/activity.log` with timestamp, user, hostname, working directory, exit code, and command.
- Install metadata written to `~/.config/devbox/metadata.json` on every run.
- Security baseline report written to `~/.config/devbox/security/baseline-report.txt`.
- Audit logs older than 90 days are compressed (gzip).

**Current gap:** Logs are local only. No central SIEM or log aggregation is configured yet.  
**Compensating control:** IT can collect logs via MDM agent on a scheduled basis.  
**Planned remediation:** Integrate with Datadog / Splunk log shipper. Target date: <!-- set date -->.

---

### A.8.20 — Networks Security

**What DevBox does:**
- SSH client config enforces strong key exchange algorithms (`curve25519-sha256`), strong ciphers (`chacha20-poly1305`, `aes256-gcm`), and strong MACs (`hmac-sha2-512-etm`).
- SSH password authentication disabled.
- ForwardAgent and ForwardX11 disabled (prevents credential forwarding attacks).

---

### A.8.24 — Use of Cryptography

**What DevBox does:**
- Enforces GPG commit and tag signing (`commit.gpgsign = true`, `tag.gpgsign = true`).
- GPG config enforces AES256, SHA512, SHA384 — blocks weak algorithms.
- SSH key policy enforces ed25519 only. RSA key use triggers a warning.
- `sops` installed for encrypting secrets in version control.
- `age` installed as a modern file encryption tool.

**Evidence:** `git config --global commit.gpgsign` returns `true`. `~/.gnupg/gpg.conf` lists enforced algorithms.

---

### A.8.25 — Secure Development Lifecycle

**What DevBox does:**
- Commit-msg hook enforces Conventional Commits format — creates an auditable, structured change history.
- Pre-push hook blocks pushes to non-company GitHub orgs (set `DEVBOX_COMPANY_GITHUB_ORG`).
- VS Code `ShellCheck` extension lints shell scripts on save.
- `hadolint` installed for Dockerfile linting.
- `trivy` installed for container image vulnerability scanning.
- `tflint` and `infracost` installed for Terraform review (devops profile).

---

## Controls Outside DevBox Scope

These controls apply to developer workstations but are enforced at the MDM or IT policy level. Document them in your ISMS separately.

| Control | Annex A Reference | Enforcement Method |
|---|---|---|
| Full disk encryption | A.8.3 | MDM (e.g. Jamf, Kandji, Intune) |
| Screen lock — max 5 min inactivity | A.8.3 | MDM policy |
| Host-based firewall | A.8.20 | MDM or IT-managed UFW config |
| Antivirus / EDR agent | A.8.7 | MDM (e.g. CrowdStrike, SentinelOne) |
| OS patch management | A.8.8 | MDM unattended-upgrades policy |
| Device encryption key escrow | A.8.24 | MDM |
| Remote wipe capability | A.8.1 | MDM |
| BIOS/UEFI password | A.8.3 | IT hardware provisioning |

---

## Accepted Risks

| Risk | Rationale | Owner | Review Date |
|---|---|---|---|
| Local-only audit logs | No SIEM yet. Logs stored locally. Risk: logs lost if machine wiped before collection. | Platform team | <!-- set --> |
| No secrets manager yet | Developers use env vars and `.env` files (git-ignored). Risk: secrets in memory or local disk. | Security team | <!-- set --> |
| Nix pulls from cache.nixos.org | Public Nix cache used as fallback. Risk: supply chain. Mitigated by private Nix cache when configured. | Platform team | <!-- set --> |

---

## Evidence Collection Checklist (for auditors)

Run this on any developer machine to collect evidence:

```bash
# 1. Baseline report
cat ~/.config/devbox/security/baseline-report.txt

# 2. GPG signing enforced
git config --global commit.gpgsign

# 3. SSH config hardened
grep "PasswordAuthentication" ~/.ssh/config

# 4. Global gitignore active
git config --global core.excludesFile

# 5. Hooks installed
ls -la ~/.config/git/hooks/

# 6. Audit log sample
tail -20 ~/.config/devbox/audit/activity.log

# 7. Install metadata
cat ~/.config/devbox/metadata.json

# 8. Registry config (npm)
npm config get registry

# 9. Registry config (pip)
cat ~/.config/pip/pip.conf
```

---

## Change Log

| Version | Date | Change | Author |
|---|---|---|---|
| 1.0.0 | 22 May 2026 | Initial release | <!-- name --> |