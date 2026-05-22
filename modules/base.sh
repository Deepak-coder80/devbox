#!/usr/bin/env bash
# =============================================================================
# DevBox — base.sh
# Runs for every developer profile, every role.
# Installs user-space tools only. No sudo required.
# Compatible: Ubuntu 20.04+ / Debian 11+
# =============================================================================

set -euo pipefail

# -----------------------------------------------------------------------------
# Helpers
# -----------------------------------------------------------------------------

DEVBOX_LOG="$HOME/.config/devbox/install.log"
DEVBOX_CONFIG_DIR="$HOME/.config/devbox"

log()  { echo "[$(date '+%Y-%m-%d %H:%M:%S')] [INFO]  $*" | tee -a "$DEVBOX_LOG"; }
warn() { echo "[$(date '+%Y-%m-%d %H:%M:%S')] [WARN]  $*" | tee -a "$DEVBOX_LOG"; }
fail() { echo "[$(date '+%Y-%m-%d %H:%M:%S')] [ERROR] $*" | tee -a "$DEVBOX_LOG"; exit 1; }

already_installed() {
  command -v "$1" &>/dev/null
}

# -----------------------------------------------------------------------------
# Bootstrap
# -----------------------------------------------------------------------------

bootstrap() {
  log "=== DevBox base setup started ==="
  log "User: $(whoami)"
  log "Hostname: $(hostname)"
  log "OS: $(lsb_release -ds 2>/dev/null || cat /etc/os-release | grep PRETTY_NAME | cut -d= -f2)"

  mkdir -p "$DEVBOX_CONFIG_DIR"
  mkdir -p "$HOME/.local/bin"
  mkdir -p "$HOME/.local/share"
  mkdir -p "$HOME/.config"

  # Ensure ~/.local/bin is in PATH for this session
  export PATH="$HOME/.local/bin:$PATH"
}

# -----------------------------------------------------------------------------
# Nix (user-mode, no sudo)
# Nix is the primary package manager — all tools flow through it.
# -----------------------------------------------------------------------------

install_nix() {
  if already_installed nix; then
    log "Nix already installed — skipping"
    return
  fi

  log "Installing Nix (user-mode, daemonless)..."

  # Determinate Systems installer — works without root
  curl -fsSL https://install.determinate.systems/nix \
    | bash -s -- install linux \
      --init none \
      --no-confirm \
      --extra-conf "sandbox = false"

  # Source nix for this session
  # shellcheck source=/dev/null
  source "$HOME/.nix-profile/etc/profile.d/nix.sh" 2>/dev/null || true

  log "Nix installed: $(nix --version)"
}

# -----------------------------------------------------------------------------
# mise — language runtime manager (Node, Python, Go, Java, Ruby)
# Replaces nvm, pyenv, rbenv, sdkman — one tool for all runtimes.
# -----------------------------------------------------------------------------

install_mise() {
  if already_installed mise; then
    log "mise already installed — skipping"
    return
  fi

  log "Installing mise..."

  curl -fsSL https://mise.run | bash

  export PATH="$HOME/.local/bin:$PATH"

  # Activate mise in bash profile
  if ! grep -q 'mise activate' "$HOME/.bashrc" 2>/dev/null; then
    echo 'eval "$(mise activate bash)"' >> "$HOME/.bashrc"
  fi

  log "mise installed: $(mise --version)"
}

# -----------------------------------------------------------------------------
# Core CLI tools via Nix
# All sourced from your private registry — see registry.sh
# -----------------------------------------------------------------------------

install_core_tools() {
  log "Installing core CLI tools..."

  local tools=(
    "git"
    "curl"
    "wget"
    "jq"          # JSON processing
    "yq"          # YAML processing
    "ripgrep"     # Fast grep (rg)
    "fd"          # Fast find
    "bat"         # Better cat
    "eza"         # Better ls
    "fzf"         # Fuzzy finder
    "direnv"      # Per-project env vars
    "gnupg"       # GPG — required for signed commits
    "pinentry"    # GPG passphrase entry
    "age"         # Modern file encryption
    "sops"        # Secrets in version control
    "shellcheck"  # Shell script linter
    "tmux"        # Terminal multiplexer
    "htop"        # Process monitor
    "ncdu"        # Disk usage
    "tree"        # Directory visualiser
    "unzip"
    "zip"
  )

  for tool in "${tools[@]}"; do
    if nix profile list 2>/dev/null | grep -q "$tool"; then
      log "$tool already in nix profile — skipping"
    else
      log "Installing $tool..."
      nix profile install "nixpkgs#$tool" 2>>"$DEVBOX_LOG" || warn "Failed to install $tool — check registry config"
    fi
  done

  log "Core tools installed"
}

# -----------------------------------------------------------------------------
# Bash config
# Sets aliases, PATH, direnv hook, mise hook, shell hardening options
# -----------------------------------------------------------------------------

configure_bash() {
  log "Configuring bash..."

  local bashrc="$HOME/.bashrc"
  local devbox_bashrc="$HOME/.config/devbox/devbox.bashrc"

  # Write our config to a separate file — cleaner, avoids clobbering user's bashrc
  cat > "$devbox_bashrc" <<'BASHRC'
# =============================================================================
# DevBox — shell config
# Auto-generated. Do not edit manually.
# =============================================================================

# --- PATH ---
export PATH="$HOME/.local/bin:$HOME/.nix-profile/bin:$PATH"

# --- Nix ---
if [ -f "$HOME/.nix-profile/etc/profile.d/nix.sh" ]; then
  source "$HOME/.nix-profile/etc/profile.d/nix.sh"
fi

# --- mise (runtime manager) ---
if command -v mise &>/dev/null; then
  eval "$(mise activate bash)"
fi

# --- direnv ---
if command -v direnv &>/dev/null; then
  eval "$(direnv hook bash)"
fi

# --- Aliases ---
alias ls='eza --icons --group-directories-first'
alias ll='eza -alh --icons --group-directories-first'
alias lt='eza --tree --icons --level=2'
alias cat='bat --style=auto'
alias grep='rg'
alias find='fd'
alias ..='cd ..'
alias ...='cd ../..'
alias g='git'
alias gst='git status'
alias glog='git log --oneline --graph --decorate'

# --- Security: no history for sensitive commands ---
export HISTIGNORE='*secret*:*password*:*token*:*key*:export AWS*:export GITHUB*'
export HISTCONTROL=ignoreboth
export HISTSIZE=5000
export HISTFILESIZE=10000

# --- umask: files default to 640, dirs to 750 ---
umask 027

# --- Editor ---
export EDITOR=code
export VISUAL=code

# --- Locale ---
export LANG=en_US.UTF-8
export LC_ALL=en_US.UTF-8

BASHRC

  # Source devbox config from main bashrc (idempotent)
  if ! grep -q 'devbox.bashrc' "$bashrc" 2>/dev/null; then
    echo '' >> "$bashrc"
    echo '# DevBox config' >> "$bashrc"
    echo '[ -f "$HOME/.config/devbox/devbox.bashrc" ] && source "$HOME/.config/devbox/devbox.bashrc"' >> "$bashrc"
  fi

  log "Bash configured"
}

# -----------------------------------------------------------------------------
# direnv — per-project environment variables
# Prevents devs from putting secrets in ~/.bashrc
# -----------------------------------------------------------------------------

configure_direnv() {
  log "Configuring direnv..."

  local direnv_config="$HOME/.config/direnv/direnvrc"
  mkdir -p "$(dirname "$direnv_config")"

  cat > "$direnv_config" <<'DIRENVRC'
# DevBox direnv global config
# Layout helpers for common runtimes

layout_python() {
  local python="${1:-python3}"
  [[ $# -gt 0 ]] && shift
  unset PYTHONHOME
  if [[ -n $VIRTUAL_ENV ]]; then
    VIRTUAL_ENV=$(realpath "${VIRTUAL_ENV}")
  else
    local python_version
    python_version=$("$python" -c "import platform; print(platform.python_version())")
    VIRTUAL_ENV="$PWD/.venv-${python_version}"
  fi
  export VIRTUAL_ENV
  if [[ ! -d $VIRTUAL_ENV ]]; then
    log_status "Creating virtualenv..."
    "$python" -m venv "$VIRTUAL_ENV"
  fi
  PATH_add "$VIRTUAL_ENV/bin"
}

layout_node() {
  PATH_add node_modules/.bin
}
DIRENVRC

  log "direnv configured"
}

# -----------------------------------------------------------------------------
# Git base config
# Signing enforcement is handled in security.sh
# This sets the non-security defaults
# -----------------------------------------------------------------------------

configure_git_base() {
  log "Configuring git base settings..."

  git config --global core.autocrlf input
  git config --global core.editor "code --wait"
  git config --global pull.rebase true
  git config --global push.default current
  git config --global init.defaultBranch main
  git config --global fetch.prune true
  git config --global diff.colorMoved zebra
  git config --global rerere.enabled true

  # Better diffs
  git config --global core.pager "bat --style=plain"

  # Enforce SSH for GitHub/GitLab — no HTTPS tokens on disk
  git config --global url."git@github.com:".insteadOf "https://github.com/"
  git config --global url."git@gitlab.com:".insteadOf "https://gitlab.com/"

  log "Git base config done"
}

# -----------------------------------------------------------------------------
# Write install metadata
# Fed into your ISO 27001 audit trail
# -----------------------------------------------------------------------------

write_metadata() {
  local meta_file="$DEVBOX_CONFIG_DIR/metadata.json"

  cat > "$meta_file" <<JSON
{
  "installed_at": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
  "installed_by": "$(whoami)",
  "hostname": "$(hostname)",
  "profile": "${DEVBOX_PROFILE:-unknown}",
  "devbox_version": "${DEVBOX_VERSION:-unknown}",
  "os": "$(lsb_release -ds 2>/dev/null || echo unknown)",
  "kernel": "$(uname -r)",
  "nix_version": "$(nix --version 2>/dev/null || echo not_installed)",
  "mise_version": "$(mise --version 2>/dev/null || echo not_installed)"
}
JSON

  log "Metadata written to $meta_file"
}

# -----------------------------------------------------------------------------
# Main
# -----------------------------------------------------------------------------

main() {
  bootstrap
  install_nix
  install_mise
  install_core_tools
  configure_bash
  configure_direnv
  configure_git_base
  write_metadata
  log "=== base.sh complete ==="
}

main "$@"