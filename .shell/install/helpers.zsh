#!/usr/bin/env zsh

# Environment Setup
typeset -g INSTALL_DIR="${0:A:h}"
typeset -g PACKAGES_DIR="${INSTALL_DIR}/packages"
typeset -g PLUGINS_DIR="${INSTALL_DIR}/plugins"

# Install a package using available package manager
pkg_install() {
  local pkg="$1"
  local output
  local exit_code

  if command -v yay &>/dev/null; then
    # Try to install and capture output/exit code
    output=$(yay -S --noconfirm "$pkg" 2>&1)
    exit_code=$?
    
    if (( exit_code != 0 )); then
      if [[ "$output" == *"is not available for the 'aarch64' architecture"* ]]; then
        print -P "  %F{yellow}⚠%f %B${pkg}%b is not available for aarch64, skipping"
        return 0
      fi
      print -P "  %F{red}✗%f Failed to install %B${pkg}%b"
      echo "$output"
      return $exit_code
    fi
  elif command -v pacman &>/dev/null; then
    sudo pacman -S --noconfirm "$pkg"
  else
    print -P "  %F{red}✗%f No package manager found (yay/pacman)"
    return 1
  fi
}

# Check if a package is already installed (covers binaries and package DB)
pkg_is_installed() {
  local pkg="$1"

  # Known package-to-binary, version, or service aliases
  case "$pkg" in
    tmux)
      if command -v tmux &>/dev/null; then
        local ver="$(tmux -V 2>/dev/null | awk '{print $2}')"
        [[ "$ver" == 3.8* ]] && return 0
      fi
      return 1
      ;;
    mpv-wallpaper) command -v mpvpaper &>/dev/null && return 0 ;;
    upscayl-bin) command -v upscayl &>/dev/null && return 0 ;;
    apm-unix) command -v apm &>/dev/null && return 0 ;;
    battery) [[ ! -f /etc/systemd/system/battery-charge-threshold.service ]] && grep -qE '^CHARGE_CONTROL_END_THRESHOLD=[0-9]{2}$' /etc/udev/macsmc-battery.conf 2>/dev/null && return 0 ;;
    usb-quirks) grep -qF 'options usb-storage quirks=5910:13fd:u' /etc/modprobe.d/sionzoon-uas-quirk.conf 2>/dev/null && return 0 ;;
    opencode-bin) command -v opencode &>/dev/null && return 0 ;;
    zen-browser-bin) command -v zen-browser &>/dev/null && return 0 ;;
    crush-bin) command -v crush &>/dev/null && return 0 ;;
    visual-studio-code-bin) command -v code &>/dev/null && return 0 ;;
    pacsea-bin) command -v pacsea &>/dev/null && return 0 ;;
    bitwarden-bin) command -v bitwarden &>/dev/null && return 0 ;;
    bitwarden-cli) command -v bw &>/dev/null && return 0 ;;
    ente-auth) command -v ente-auth &>/dev/null || command -v enteauth &>/dev/null && return 0 ;;
    aws-cli-v2) command -v aws &>/dev/null && return 0 ;;
    obs-studio) command -v obs &>/dev/null && return 0 ;;
    waymaker) command -v wm &>/dev/null && return 0 ;;
    quartz) [[ -f "${QUARTZ_DIR:-$HOME/.local/share/quartz}/quartz/bootstrap-cli.mjs" && -d "${QUARTZ_DIR:-$HOME/.local/share/quartz}/node_modules" ]] && return 0 ;;
  esac

  # If the binary exists in PATH, consider it installed
  if command -v "$pkg" &>/dev/null; then
    return 0
  fi

  # Fallback to package database check
  if command -v yay &>/dev/null; then
    yay -Qi "$pkg" &>/dev/null && return 0
  elif command -v pacman &>/dev/null; then
    pacman -Qi "$pkg" &>/dev/null && return 0
  fi

  return 1
}

# Run package installation scripts
install_packages() {
  local -a items=("$@")

  (( ${#items[@]} == 0 )) && return

  print -P "%F{blue}:: %BPackages%b%f"

  for item in "${items[@]}"; do
    if pkg_is_installed "$item"; then
      print -P "  %F{cyan}✓%f %B${item}%b already installed"
      continue
    fi

    local script="${PACKAGES_DIR}/${item}.zsh"
    if [[ -f "$script" ]]; then
      print -P "  %F{green}→%f Installing %B${item}%b..."
      source "$script" || print -P "  %F{red}✗%f %B${item}%b failed, skipping"
    else
      print -P "  %F{yellow}→%f Installing %B${item}%b via package manager..."
      pkg_install "$item" || print -P "  %F{red}✗%f %B${item}%b failed, skipping"
    fi
  done
}

# Run plugin installation scripts
install_plugins() {
  local -a items=("$@")

  (( ${#items[@]} == 0 )) && return

  print -P "%F{blue}:: %BPlugins%b%f"

  for item in "${items[@]}"; do
    local script="${PLUGINS_DIR}/${item}.zsh"
    if [[ -f "$script" ]]; then
      print -P "  %F{green}→%f Installing %B${item}%b..."
      source "$script"
    else
      print -P "  %F{yellow}⚠%f Script for %B${item}%b not found"
    fi
  done
}
