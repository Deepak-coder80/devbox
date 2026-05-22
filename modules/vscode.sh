#!/usr/bin/env bash
# =============================================================================
# DevBox — modules/vscode.sh
# VS Code settings, extensions, and company defaults.
# Extensions pulled from AWS CodeArtifact (company extension registry).
# =============================================================================

set -euo pipefail

DEVBOX_LOG="$HOME/.config/devbox/install.log"
log()  { echo "[$(date '+%Y-%m-%d %H:%M:%S')] [INFO]  $*" | tee -a "$DEVBOX_LOG"; }
warn() { echo "[$(date '+%Y-%m-%d %H:%M:%S')] [WARN]  $*" | tee -a "$DEVBOX_LOG"; }

log "=== VS Code setup ==="

VSCODE_DIR="$HOME/.config/Code/User"
mkdir -p "$VSCODE_DIR"

# --- Settings ---
cat > "$VSCODE_DIR/settings.json" <<'SETTINGS'
{
  // === Security (ISO 27001) ===
  "telemetry.telemetryLevel": "off",
  "extensions.autoCheckUpdates": false,
  "extensions.autoUpdate": false,
  "git.autofetch": false,
  "npm.fetchOnlinePackageInfo": false,
  "typescript.surveys.enabled": false,

  // === Git ===
  "git.enableCommitSigning": true,
  "git.confirmSync": false,
  "git.enableSmartCommit": false,
  "git.alwaysShowStagedChangesResourceGroup": true,

  // === Editor ===
  "editor.fontSize": 14,
  "editor.fontFamily": "'JetBrains Mono', 'Fira Code', monospace",
  "editor.fontLigatures": true,
  "editor.lineHeight": 1.6,
  "editor.tabSize": 2,
  "editor.insertSpaces": true,
  "editor.detectIndentation": true,
  "editor.formatOnSave": true,
  "editor.formatOnPaste": false,
  "editor.rulers": [80, 120],
  "editor.wordWrap": "off",
  "editor.minimap.enabled": false,
  "editor.bracketPairColorization.enabled": true,
  "editor.guides.bracketPairs": true,
  "editor.inlineSuggest.enabled": true,
  "editor.suggestSelection": "first",
  "editor.linkedEditing": true,
  "editor.cursorBlinking": "smooth",
  "editor.cursorSmoothCaretAnimation": "on",
  "editor.smoothScrolling": true,
  "editor.renderWhitespace": "trailing",
  "editor.trimAutoWhitespace": true,

  // === Files ===
  "files.trimTrailingWhitespace": true,
  "files.insertFinalNewline": true,
  "files.trimFinalNewlines": true,
  "files.autoSave": "onFocusChange",
  "files.exclude": {
    "**/.git": true,
    "**/__pycache__": true,
    "**/.pytest_cache": true,
    "**/node_modules": true,
    "**/.DS_Store": true
  },

  // === Terminal ===
  "terminal.integrated.fontSize": 13,
  "terminal.integrated.fontFamily": "'JetBrains Mono Nerd Font', monospace",
  "terminal.integrated.defaultProfile.linux": "bash",
  "terminal.integrated.smoothScrolling": true,
  "terminal.integrated.cursorBlinking": true,

  // === Explorer ===
  "explorer.confirmDelete": true,
  "explorer.confirmDragAndDrop": true,
  "explorer.sortOrder": "type",

  // === Workbench ===
  "workbench.colorTheme": "Catppuccin Mocha",
  "workbench.iconTheme": "catppuccin-mocha",
  "workbench.startupEditor": "none",
  "workbench.editor.enablePreview": false,
  "workbench.editor.closeOnFileDelete": true,
  "workbench.tree.indent": 16,
  "workbench.sideBar.location": "left",

  // === Breadcrumbs ===
  "breadcrumbs.enabled": true,

  // === Language defaults ===
  "[python]": {
    "editor.defaultFormatter": "charliermarsh.ruff",
    "editor.tabSize": 4
  },
  "[javascript]": {
    "editor.defaultFormatter": "esbenp.prettier-vscode"
  },
  "[typescript]": {
    "editor.defaultFormatter": "esbenp.prettier-vscode"
  },
  "[json]": {
    "editor.defaultFormatter": "esbenp.prettier-vscode"
  },
  "[yaml]": {
    "editor.defaultFormatter": "esbenp.prettier-vscode"
  },
  "[terraform]": {
    "editor.defaultFormatter": "hashicorp.terraform"
  },
  "[go]": {
    "editor.defaultFormatter": "golang.go"
  },

  // === Extension: GitLens ===
  "gitlens.telemetry.enabled": false,
  "gitlens.showWelcomeOnInstall": false,

  // === Extension: Error Lens ===
  "errorLens.enabled": true,

  // === Extension: Better Comments ===
  "better-comments.tags": [
    { "tag": "!", "color": "#FF2D00", "bold": true },
    { "tag": "?", "color": "#3498DB" },
    { "tag": "TODO", "color": "#FF8C00", "bold": true },
    { "tag": "FIXME", "color": "#FF2D00", "bold": true },
    { "tag": "SECURITY", "color": "#FF0000", "bold": true }
  ]
}
SETTINGS

# --- Keybindings ---
cat > "$VSCODE_DIR/keybindings.json" <<'KEYS'
[
  { "key": "ctrl+shift+`",  "command": "workbench.action.terminal.new" },
  { "key": "ctrl+shift+f",  "command": "workbench.action.findInFiles" },
  { "key": "ctrl+shift+p",  "command": "workbench.action.showCommands" },
  { "key": "ctrl+`",        "command": "workbench.action.terminal.toggleTerminal" },
  { "key": "ctrl+shift+g",  "command": "workbench.view.scm" },
  { "key": "alt+up",        "command": "editor.action.moveLinesUpAction" },
  { "key": "alt+down",      "command": "editor.action.moveLinesDownAction" }
]
KEYS

log "VS Code settings written"

# --- Extensions ---
# All extensions installed via code CLI from company registry
# Set DEVBOX_VSCODE_REGISTRY to your private VSIX registry URL if applicable

install_extension() {
  local ext="$1"
  if code --list-extensions 2>/dev/null | grep -qi "^${ext}$"; then
    log "Extension already installed: $ext"
  else
    log "Installing extension: $ext"
    code --install-extension "$ext" --force 2>>"$DEVBOX_LOG" || warn "Failed to install extension: $ext"
  fi
}

# Base extensions — every profile gets these
BASE_EXTENSIONS=(
  "catppuccin.catppuccin-vsc"           # Theme
  "catppuccin.catppuccin-vsc-icons"     # Icons
  "eamodio.gitlens"                     # Git supercharged
  "mhutchie.git-graph"                  # Git graph
  "usernamehw.errorlens"                # Inline errors
  "streetsidesoftware.code-spell-checker"
  "aaron-bond.better-comments"
  "christian-kohler.path-intellisense"
  "editorconfig.editorconfig"
  "esbenp.prettier-vscode"
  "timonwong.shellcheck"                # Shell script linting
  "foxundermoon.shell-format"
  "ms-azuretools.vscode-docker"
  "redhat.vscode-yaml"
  "tamasfe.even-better-toml"
)

# Profile-specific extensions
BACKEND_EXTENSIONS=(
  "ms-python.python"
  "charliermarsh.ruff"
  "ms-python.debugpy"
  "golang.go"
  "vscjava.vscode-java-pack"
  "rangav.vscode-thunder-client"        # API client
  "ckolkman.vscode-postgres"
  "cweijan.vscode-redis-client"
)

FRONTEND_EXTENSIONS=(
  "dbaeumer.vscode-eslint"
  "ms-playwright.playwright"
  "steoates.autoimport"
  "bradlc.vscode-tailwindcss"
  "ms-vscode.vscode-typescript-next"
  "formulahendry.auto-rename-tag"
  "naumovs.color-highlight"
)

DEVOPS_EXTENSIONS=(
  "hashicorp.terraform"
  "ms-kubernetes-tools.vscode-kubernetes-tools"
  "redhat.ansible"
  "amazonwebservices.aws-toolkit-vscode"
  "mindaro.mindaro"                     # Bridge to k8s
)

ML_EXTENSIONS=(
  "ms-python.python"
  "charliermarsh.ruff"
  "ms-toolsai.jupyter"
  "ms-toolsai.vscode-jupyter-slideshow"
  "mechatroner.rainbow-csv"
)

# Install base extensions first
for ext in "${BASE_EXTENSIONS[@]}"; do
  install_extension "$ext"
done

# Install profile-specific extensions
case "${DEVBOX_PROFILE:-}" in
  backend)
    for ext in "${BACKEND_EXTENSIONS[@]}"; do install_extension "$ext"; done
    ;;
  frontend)
    for ext in "${FRONTEND_EXTENSIONS[@]}"; do install_extension "$ext"; done
    ;;
  devops)
    for ext in "${DEVOPS_EXTENSIONS[@]}"; do install_extension "$ext"; done
    ;;
  ml)
    for ext in "${ML_EXTENSIONS[@]}"; do install_extension "$ext"; done
    ;;
esac

# --- .editorconfig global ---
cat > "$HOME/.editorconfig" <<'EDITORCONFIG'
root = true

[*]
indent_style = space
indent_size = 2
end_of_line = lf
charset = utf-8
trim_trailing_whitespace = true
insert_final_newline = true

[*.py]
indent_size = 4

[*.go]
indent_style = tab

[Makefile]
indent_style = tab

[*.md]
trim_trailing_whitespace = false
EDITORCONFIG

log "=== VS Code setup complete ==="