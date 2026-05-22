#!/usr/bin/env bash
# =============================================================================
# DevBox — modules/gui.sh
# Terminal, fonts, shell prompt.
# No sudo. All user-space.
# =============================================================================

set -euo pipefail

DEVBOX_LOG="$HOME/.config/devbox/install.log"
log()  { echo "[$(date '+%Y-%m-%d %H:%M:%S')] [INFO]  $*" | tee -a "$DEVBOX_LOG"; }
warn() { echo "[$(date '+%Y-%m-%d %H:%M:%S')] [WARN]  $*" | tee -a "$DEVBOX_LOG"; }

log "=== GUI / terminal setup ==="

FONTS_DIR="$HOME/.local/share/fonts"
mkdir -p "$FONTS_DIR"

# --- JetBrains Mono Nerd Font ---
install_jetbrains_nerd_font() {
  if ls "$FONTS_DIR/JetBrainsMono"* 2>/dev/null | grep -q ".ttf"; then
    log "JetBrains Mono Nerd Font already installed"
    return
  fi

  log "Installing JetBrains Mono Nerd Font..."
  local font_url="https://github.com/ryanoasis/nerd-fonts/releases/latest/download/JetBrainsMono.tar.xz"
  local tmp_dir
  tmp_dir=$(mktemp -d)

  curl -fsSL "$font_url" -o "$tmp_dir/JetBrainsMono.tar.xz" 2>>"$DEVBOX_LOG" \
    && tar -xf "$tmp_dir/JetBrainsMono.tar.xz" -C "$tmp_dir" \
    && find "$tmp_dir" -name "*.ttf" -exec cp {} "$FONTS_DIR/" \; \
    && fc-cache -fv "$FONTS_DIR" 2>>"$DEVBOX_LOG" \
    || warn "Font install failed — install manually from nerdfonts.com"

  rm -rf "$tmp_dir"
  log "JetBrains Mono Nerd Font installed"
}

# --- Starship prompt ---
install_starship() {
  if command -v starship &>/dev/null; then
    log "Starship already installed"
  else
    log "Installing Starship prompt..."
    nix profile install "nixpkgs#starship" 2>>"$DEVBOX_LOG" || warn "Starship install failed"
  fi

  # Company starship config
  mkdir -p "$HOME/.config"
  cat > "$HOME/.config/starship.toml" <<'STARSHIP'
# DevBox Starship config
# Catppuccin Mocha palette

palette = "catppuccin_mocha"

format = """
[░▒▓](surface1)\
[  ](bg:surface1 fg:text)\
[](bg:blue fg:surface1)\
$directory\
[](fg:blue bg:green)\
$git_branch\
$git_status\
[](fg:green bg:yellow)\
$nodejs\
$python\
$golang\
$java\
[](fg:yellow bg:surface1)\
$cmd_duration\
[](fg:surface1)\
\n$character"""

[directory]
style = "bg:blue fg:base"
format = "[ $path ]($style)"
truncation_length = 3
truncation_symbol = "…/"

[git_branch]
style = "bg:green fg:base"
format = "[ $symbol$branch ]($style)"
symbol = " "

[git_status]
style = "bg:green fg:base"
format = "[$all_status$ahead_behind]($style)"
conflicted = "⚡"
ahead = "⇡${count}"
behind = "⇣${count}"
untracked = "?"
modified = "!"
staged = "+"
renamed = "»"
deleted = "✘"

[nodejs]
style = "bg:yellow fg:base"
format = "[ $symbol$version ]($style)"
symbol = " "

[python]
style = "bg:yellow fg:base"
format = "[ $symbol$version ]($style)"
symbol = " "

[golang]
style = "bg:yellow fg:base"
format = "[ $symbol$version ]($style)"
symbol = " "

[java]
style = "bg:yellow fg:base"
format = "[ $symbol$version ]($style)"
symbol = " "

[cmd_duration]
style = "bg:surface1 fg:text"
format = "[ ⏱ $duration ]($style)"
min_time = 2000

[character]
success_symbol = "[❯](bold green)"
error_symbol = "[❯](bold red)"

[palettes.catppuccin_mocha]
rosewater = "#f5e0dc"
flamingo = "#f2cdcd"
pink = "#f5c2e7"
mauve = "#cba6f7"
red = "#f38ba8"
maroon = "#eba0ac"
peach = "#fab387"
yellow = "#f9e2af"
green = "#a6e3a1"
teal = "#94e2d5"
sky = "#89dceb"
sapphire = "#74c7ec"
blue = "#89b4fa"
lavender = "#b4befe"
text = "#cdd6f4"
subtext1 = "#bac2de"
subtext0 = "#a6adc8"
overlay2 = "#9399b2"
overlay1 = "#7f849c"
overlay0 = "#6c7086"
surface2 = "#585b70"
surface1 = "#45475a"
surface0 = "#313244"
base = "#1e1e2e"
mantle = "#181825"
crust = "#11111b"
STARSHIP

  # Add to bashrc
  local devbox_bashrc="$HOME/.config/devbox/devbox.bashrc"
  if ! grep -q 'starship init' "$devbox_bashrc" 2>/dev/null; then
    echo 'eval "$(starship init bash)"' >> "$devbox_bashrc"
  fi

  log "Starship configured"
}

# --- WezTerm terminal (user-space install via Nix) ---
install_wezterm() {
  if command -v wezterm &>/dev/null; then
    log "WezTerm already installed"
  else
    log "Installing WezTerm..."
    nix profile install "nixpkgs#wezterm" 2>>"$DEVBOX_LOG" || warn "WezTerm install failed — install manually from wezfurlong.org"
  fi

  mkdir -p "$HOME/.config/wezterm"
  cat > "$HOME/.config/wezterm/wezterm.lua" <<'WEZTERM'
-- DevBox WezTerm config
-- Catppuccin Mocha theme

local wezterm = require 'wezterm'
local config = {}

-- Theme
config.color_scheme = 'Catppuccin Mocha'

-- Font
config.font = wezterm.font('JetBrains Mono Nerd Font', { weight = 'Regular' })
config.font_size = 13.0
config.line_height = 1.2

-- Window
config.window_background_opacity = 0.95
config.window_padding = { left = 12, right = 12, top = 10, bottom = 10 }
config.window_decorations = 'RESIZE'
config.initial_cols = 220
config.initial_rows = 50

-- Tab bar
config.use_fancy_tab_bar = false
config.tab_bar_at_bottom = true
config.hide_tab_bar_if_only_one_tab = true
config.tab_max_width = 32

-- Scrollback
config.scrollback_lines = 10000

-- Cursor
config.default_cursor_style = 'BlinkingBar'
config.cursor_blink_rate = 500

-- Bell — silent
config.audible_bell = 'Disabled'

-- Keys
config.keys = {
  { key = 't', mods = 'CTRL|SHIFT', action = wezterm.action.SpawnTab 'CurrentPaneDomain' },
  { key = 'w', mods = 'CTRL|SHIFT', action = wezterm.action.CloseCurrentTab { confirm = true } },
  { key = 'LeftArrow', mods = 'CTRL|SHIFT', action = wezterm.action.ActivateTabRelative(-1) },
  { key = 'RightArrow', mods = 'CTRL|SHIFT', action = wezterm.action.ActivateTabRelative(1) },
  { key = '-', mods = 'CTRL', action = wezterm.action.DecreaseFontSize },
  { key = '=', mods = 'CTRL', action = wezterm.action.IncreaseFontSize },
  { key = '0', mods = 'CTRL', action = wezterm.action.ResetFontSize },
}

return config
WEZTERM

  log "WezTerm configured"
}

# --- GNOME tweaks (no sudo, gsettings only) ---
configure_gnome() {
  if ! command -v gsettings &>/dev/null; then
    log "gsettings not available — skipping GNOME tweaks"
    return
  fi

  log "Applying GNOME settings..."

  gsettings set org.gnome.desktop.interface color-scheme prefer-dark 2>/dev/null || true
  gsettings set org.gnome.desktop.interface monospace-font-name 'JetBrains Mono Nerd Font 12' 2>/dev/null || true
  gsettings set org.gnome.desktop.interface clock-show-weekday true 2>/dev/null || true
  gsettings set org.gnome.desktop.interface clock-show-seconds false 2>/dev/null || true
  gsettings set org.gnome.desktop.wm.preferences button-layout 'appmenu:minimize,maximize,close' 2>/dev/null || true
  gsettings set org.gnome.desktop.peripherals.touchpad tap-to-click true 2>/dev/null || true
  gsettings set org.gnome.desktop.peripherals.touchpad natural-scroll false 2>/dev/null || true

  log "GNOME settings applied"
}

# --- Main ---
install_jetbrains_nerd_font
install_starship
install_wezterm
configure_gnome

log "=== GUI / terminal setup complete ==="