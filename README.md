# DevBox

One command. Fully provisioned developer environment. ISO 27001 compliant.

```bash
curl -fsSL https://your-gitlab.com/devbox/install.sh | bash -s -- --profile backend
```

---

## What It Does

DevBox sets up a complete developer workstation on Ubuntu/Debian in one shot. No prompts. No manual steps. Role-aware. Every install is logged and auditable.

It covers:
- Core CLI tools via Nix (user-mode, no sudo required)
- Language runtimes via `mise` (Node, Python, Go, Java)
- Role-specific tools per profile
- VS Code with company settings and extensions
- Terminal, fonts, and shell prompt (Catppuccin Mocha theme)
- ISO 27001 security controls baked in

---

## Requirements

| Requirement | Detail |
|---|---|
| OS | Ubuntu 20.04+ or Debian 11+ |
| Shell | Bash |
| Network | Access to AWS CodeArtifact |
| AWS auth | `aws configure` done before running |
| sudo | Not required |

---

## Profiles

Pick the profile that matches your role:

| Profile | Who it's for | Extra tools |
|---|---|---|
| `backend` | Backend / API devs | Docker Compose, psql, redis-cli, Go, Java, Python, httpie |
| `frontend` | Frontend / Web devs | Node LTS, pnpm, Playwright, Chromium |
| `devops` | DevOps / Infrastructure | kubectl, helm, terraform, awscli, ansible, k9s |
| `ml` | Data / ML engineers | Python 3.12, JupyterLab, pandas, scikit-learn, DVC, MLflow |

---

## Usage

### First-time setup

**Step 1 — Authenticate to AWS**

```bash
aws configure
# Enter your Access Key, Secret Key, region, and output format
```

**Step 2 — Set your CodeArtifact config**

```bash
export DEVBOX_CA_DOMAIN="your-domain"
export DEVBOX_CA_DOMAIN_OWNER="123456789012"   # Your AWS account ID
export DEVBOX_CA_REGION="us-east-1"
export DEVBOX_CA_REPO="your-repo"
```

**Step 3 — Run DevBox**

```bash
# Option A: pipe from GitLab (recommended for first install)
curl -fsSL https://your-gitlab.com/devbox/install.sh | bash -s -- --profile backend

# Option B: clone and run locally
git clone git@your-gitlab.com:your-org/devbox.git
cd devbox
bash install.sh --profile backend
```

**Step 4 — Restart your shell**

```bash
exec bash
```

**Step 5 — Set up your GPG signing key**

```bash
devbox-setup-gpg
```

Follow the printed instructions. Send your public key to IT when done.

### Updating

DevBox is idempotent. Run it again to update:

```bash
bash install.sh --profile backend
```

Nothing breaks. Existing tools are skipped. New additions are applied.

---

## File Structure

```
devbox/
├── install.sh              # Entry point
├── modules/
│   ├── base.sh             # Core tools, shell config, git base
│   ├── security.sh         # ISO 27001 controls
│   ├── registry.sh         # AWS CodeArtifact config
│   ├── vscode.sh           # VS Code settings + extensions
│   └── gui.sh              # Terminal, fonts, Starship prompt
├── profiles/
│   ├── backend.sh
│   ├── frontend.sh
│   ├── devops.sh
│   └── ml.sh
└── docs/
    └── compliance-notes.md
```

---

## ISO 27001 Controls

| Control | Annex A Reference | What DevBox Does |
|---|---|---|
| GPG commit signing | A.8.24 — Cryptography | Enforces signed commits and tags. Blocks unsigned commits. |
| SSH key policy | A.8.20, A.8.24 | Enforces ed25519 only. Blocks password auth. Strong cipher config. |
| Secret detection | A.8.12 — Data leakage | Pre-commit hook blocks AWS keys, passwords, tokens, private keys. |
| Conventional commits | A.8.25 — Secure SDLC | Commit-msg hook enforces auditable commit format. |
| Personal remote block | A.8.25 | Pre-push hook blocks pushes to non-company GitHub orgs. |
| Shell audit log | A.8.15 — Logging | Every shell command logged to `~/.config/devbox/audit/activity.log`. |
| Global gitignore | A.8.12 | Blocks `.env`, `*.pem`, `*.key`, `.aws/credentials`, `*.tfstate` from commits. |
| umask 027 | A.8.3 — Access restriction | New files default to 640, dirs to 750. |
| VS Code telemetry off | A.8.12 | Disables all VS Code and extension telemetry. |
| Registry isolation | A.8.3 | All packages routed through CodeArtifact. Public internet blocked at package level. |

### What DevBox Does NOT Cover

These controls require MDM or IT-level enforcement — document them in your ISMS:

- Full disk encryption (FDE) — enforce via MDM
- Host firewall rules — enforce via MDM or IT policy
- Screen lock timeout — enforce via MDM
- Antivirus / EDR — enforce via MDM

---

## Logs and Audit Trail

Every run writes to:

```
~/.config/devbox/install.log          # Full install log
~/.config/devbox/metadata.json        # Machine + profile snapshot
~/.config/devbox/security/baseline-report.txt  # Security control pass/fail
~/.config/devbox/audit/activity.log   # Shell command audit log (90 day retention)
```

Collect these via your MDM or a log shipper when you set up central logging.

---

## Environment Variables

| Variable | Required | Description |
|---|---|---|
| `DEVBOX_CA_DOMAIN` | Yes | CodeArtifact domain name |
| `DEVBOX_CA_DOMAIN_OWNER` | Yes | AWS account ID |
| `DEVBOX_CA_REGION` | Yes | AWS region |
| `DEVBOX_CA_REPO` | Yes | CodeArtifact repository name |
| `DEVBOX_NIX_CACHE_URL` | No | Private Nix binary cache URL |
| `DEVBOX_COMPANY_GITHUB_ORG` | No | Your GitHub org name (blocks pushes outside it) |

---

## Maintenance

### Add a new tool to all developers

Edit the relevant module or profile, push to GitLab. Devs run `bash install.sh --profile <their-profile>` to update.

### Add a new tool to one profile only

Edit `profiles/<profile>.sh`. Push. Done.

### Test before rolling out

CI runs the full script in a Docker Ubuntu container on every push:

```yaml
# .gitlab-ci.yml example
test-backend:
  image: ubuntu:22.04
  script:
    - apt-get update -qq && apt-get install -y -qq curl git
    - export DEVBOX_CA_DOMAIN=test ...
    - bash install.sh --profile backend
    - which mise && which nix && which rg  # Smoke test
```

### Rotate CodeArtifact access

Tokens auto-expire every 12 hours. The shell refresh in `devbox.bashrc` handles this automatically on each shell start.

---

## Troubleshooting

**Nix install fails**

Check that `$HOME` is not on a `noexec` mounted filesystem. Talk to IT if it is.

**CodeArtifact token error**

Run `aws sts get-caller-identity` to verify your AWS session is active. Re-run `aws configure` if not.

**GPG signing fails on commit**

```bash
gpg --list-secret-keys   # Check key exists
export GPG_TTY=$(tty)    # Fix pinentry in terminal
```

**Extension install fails**

VS Code must be installed and `code` must be in `$PATH`. Install VS Code manually first: https://code.visualstudio.com/docs/setup/linux

---

## Contributing

1. Branch from `main`
2. Test your change in a Docker Ubuntu container locally
3. Open an MR — CI must pass
4. Tag the release with a version bump

Contact the Platform team with questions.