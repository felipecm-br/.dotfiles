#!/usr/bin/env zsh

# Script to install packages

set -e

# Load helper functions
source "${0:A:h}/helpers.zsh"

echo "Starting installation..."

install_packages \
    battery \
    usb-quirks \
    atuin \
    ghostty \
    nerd-font-propo \
    keyd \
    yazi \
    chafa \
    stow \
    visual-studio-code-bin \
    p7zip \
    tmux \
    yq \
    figlet \
    lolcat \
    procs \
    duf \
    gh \
    gh-dash \
    zen-browser-bin \
    google-chrome \
    opencode-bin \
    gum \
    crush-bin \
    hugo \
    cava \
    mpv-wallpaper \
    bibata-cursor-theme-bin \
    papirus-icon-theme \
    upscayl-bin \
    aether \
    just \
    cargo \
    worktrunk \
    apm-unix \
    wf-recorder \
    ripdrag \
    cross \
    cargo-zigbuild \
    cargo-clean-all \
    waymaker \
    lazygitrs \
    ffmpegthumbnailer \
    poppler \
    mediainfo \
    ai-memory \
    ai-jail \
    ai-usagebar \
    leaf \
    pacsea-bin \
    jless \
    mcat \
    intelli-shell \
    mermaid-cli \
    bitwarden-bin \
    bitwarden-cli \
    ente-auth \
    handy \
    hibiki \
    aws-cli-v2 \
    uv \
    posting \
    vhs \
    obs-studio \
    tailscale \
    mosh \
    devin \
    claude \
    hermes \
    bun \
    openbot \
    ai-quota \
    cockpit-shutdown-save \
    waymux \
    agent-browser \
    quartz

install_plugins \
    zsh-plugins \
    tmux-plugins

echo "Installation complete."
