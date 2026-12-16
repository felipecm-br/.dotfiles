#!/usr/bin/env zsh
# Handy — free, open-source (MIT), 100% offline speech-to-text desktop app
# (Whisper / Parakeet v3 + Silero VAD). Alternative / fallback to Superwhisper.
# https://github.com/cjpais/Handy
#
# Extracts the official AppImage into ~/.local/share/handy so it runs without
# requiring FUSE2 or system gtk-layer-shell packages on Arch / Asahi aarch64.

if command -v handy &>/dev/null && [[ -x "$HOME/.local/share/handy/AppRun" ]]; then
  print -P "  %F{cyan}✓%f %Bhandy%b already installed"
  return 0
fi

local version="${HANDY_VERSION:-0.10.3}"
local arch="$(uname -m)"
local app_arch
case "$arch" in
  aarch64|arm64) app_arch="aarch64" ;;
  x86_64|amd64)  app_arch="amd64" ;;
  *)
    print -P "  %F{yellow}⚠%f %Bhandy%b has no Linux AppImage for ${arch}, skipping"
    return 0
    ;;
esac

local url="https://github.com/cjpais/Handy/releases/download/v${version}/Handy_${version}_${app_arch}.AppImage"
local install_dir="$HOME/.local/share/handy"
local tmp_dir="$(mktemp -d /tmp/handy-install.XXXXXX)"

print -P "%F{blue}  →%f Downloading %BHandy v${version}%b (${app_arch} AppImage)..."
if ! curl -fSL --progress-bar "$url" -o "$tmp_dir/Handy.AppImage"; then
  print -P "  %F{red}✗%f Failed to download Handy from ${url}"
  rm -rf "$tmp_dir"
  return 1
fi

chmod +x "$tmp_dir/Handy.AppImage"

print -P "%F{blue}  →%f Extracting AppImage to %B${install_dir}%b..."
if ! (cd "$tmp_dir" && ./Handy.AppImage --appimage-extract >/dev/null); then
  print -P "  %F{red}✗%f Failed to extract Handy AppImage"
  rm -rf "$tmp_dir"
  return 1
fi

if [[ ! -x "$tmp_dir/squashfs-root/AppRun" ]]; then
  print -P "  %F{red}✗%f Extracted Handy AppImage missing AppRun"
  rm -rf "$tmp_dir"
  return 1
fi

mkdir -p "$HOME/.local/share" "$HOME/.local/bin"
rm -rf "${install_dir}.new"
mv "$tmp_dir/squashfs-root" "${install_dir}.new"
rm -rf "$install_dir"
mv "${install_dir}.new" "$install_dir"
rm -rf "$tmp_dir"

cat > "$HOME/.local/bin/handy" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
export APPDIR="$HOME/.local/share/handy"
exec "$APPDIR/AppRun" "$@"
EOF
chmod +x "$HOME/.local/bin/handy"

print -P "  %F{green}✓%f %Bhandy v${version}%b installed to ~/.local/bin/handy"
return 0
