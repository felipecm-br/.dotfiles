#!/usr/bin/env zsh
# Install Linux USB modprobe quirks for external hardware with buggy UAS bridges.
#
# Currently configures:
#   - SIONZOON SFEW-II-PSSD (5910:13fd): disables UAS (flag `u`) so the Initio
#     bridge uses usb-storage (BOT) instead of looping on SCSI resets on the
#     Virtual CD LUN.

local conf_path="/etc/modprobe.d/sionzoon-uas-quirk.conf"
local conf_content="# Disable broken UAS protocol for SIONZOON SFEW-II-PSSD (5910:13fd)
options usb-storage quirks=5910:13fd:u"

if [[ "$(uname -s)" != "Linux" ]]; then
  print -P "  %F{yellow}⚠%f USB modprobe quirks are Linux-only. Skipping."
  return 0
fi

if [[ -f "$conf_path" ]] && grep -qF "options usb-storage quirks=5910:13fd:u" "$conf_path" 2>/dev/null; then
  print -P "  %F{cyan}✓%f %B${conf_path}%b already configured"
else
  print -P "  %F{blue}→%f Writing %B${conf_path}%b..."
  sudo mkdir -p /etc/modprobe.d
  printf '%s\n' "$conf_content" | sudo tee "$conf_path" >/dev/null
  sudo chmod 0644 "$conf_path"
  print -P "  %F{green}✓%f Installed %B${conf_path}%b"
fi

# Apply immediately if usb_storage is loaded without the quirk and idle
if [[ -r /sys/module/usb_storage/parameters/quirks ]] &&
   ! grep -qF "5910:13fd:u" /sys/module/usb_storage/parameters/quirks 2>/dev/null; then
  if sudo modprobe -r uas usb_storage 2>/dev/null && sudo modprobe usb_storage 2>/dev/null; then
    print -P "  %F{green}✓%f Reloaded %Busb_storage%b with quirk active"
  else
    print -P "  %F{yellow}⚠%f %Busb_storage%b is currently busy; quirk will apply on next replug after disconnect or reboot"
  fi
fi

print -P "  %F{green}✓%f USB quirks setup complete"
