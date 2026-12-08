#!/usr/bin/env zsh
# Install agent-browser (fast Rust CLI browser automation tool for AI agents).
# https://github.com/vercel-labs/agent-browser

if command -v agent-browser &>/dev/null; then
  print -P "  %F{cyan}✓%f %Bagent-browser%b already installed"
  return 0
fi

print -P "%F{blue}  →%f Installing %Bagent-browser%b..."
if command -v npm &>/dev/null; then
  if ! npm install -g agent-browser; then
    print -P "  %F{red}✗%f Failed to install %Bagent-browser%b via npm"
    return 1
  fi
elif command -v cargo &>/dev/null; then
  if ! cargo install agent-browser; then
    print -P "  %F{red}✗%f Failed to install %Bagent-browser%b via cargo"
    return 1
  fi
else
  print -P "  %F{red}✗%f npm or cargo is required to install %Bagent-browser%b"
  return 1
fi

# Refresh mise shims if present so the newly installed binary is on PATH immediately.
if command -v mise &>/dev/null; then
  mise reshim &>/dev/null || true
fi

# Download Chrome for Testing only when no system Chromium/Chrome binary is present.
if ! command -v google-chrome-stable &>/dev/null \
  && ! command -v google-chrome &>/dev/null \
  && ! command -v chromium &>/dev/null \
  && ! command -v chromium-browser &>/dev/null; then
  print -P "%F{blue}  →%f Downloading Chrome for Testing via %Bagent-browser install%b..."
  agent-browser install || print -P "  %F{yellow}⚠%f %Bagent-browser install%b failed (run manually if Chrome is missing)"
fi

print -P "  %F{green}✓%f %Bagent-browser%b installed successfully"
return 0
