#!/usr/bin/env zsh
# Quartz v5 — static site generator for Obsidian vaults (used by second-brain-web).
# https://github.com/jackyzha0/quartz
#
# Installed into ~/.local/share/quartz so the second-brain vault stays pure
# Markdown/Obsidian with zero node_modules or build artifacts inside it.

local quartz_dir="${QUARTZ_DIR:-$HOME/.local/share/quartz}"
local quartz_branch="${QUARTZ_BRANCH:-v5}"

if [[ -f "$quartz_dir/quartz/bootstrap-cli.mjs" && -d "$quartz_dir/node_modules" ]]; then
  print -P "  %F{cyan}✓%f %Bquartz%b already installed at ${quartz_dir}"
  return 0
fi

if ! command -v node &>/dev/null || ! command -v npm &>/dev/null; then
  print -P "  %F{red}✗%f node and npm are required to install %Bquartz%b"
  return 1
fi

mkdir -p "$(dirname "$quartz_dir")"

if [[ ! -d "$quartz_dir/.git" ]]; then
  print -P "%F{blue}  →%f Cloning %BQuartz (${quartz_branch})%b into ${quartz_dir}..."
  rm -rf "$quartz_dir"
  if ! git clone --depth 1 --branch "$quartz_branch" https://github.com/jackyzha0/quartz.git "$quartz_dir"; then
    print -P "  %F{red}✗%f Failed to clone Quartz"
    return 1
  fi
fi

print -P "%F{blue}  →%f Installing Quartz dependencies and plugins..."
if ! (cd "$quartz_dir" && npm ci --no-audit --no-fund && npm run install-plugins); then
  print -P "  %F{red}✗%f Failed to install Quartz dependencies/plugins"
  return 1
fi

print -P "  %F{green}✓%f %Bquartz%b installed at ${quartz_dir}"
return 0
