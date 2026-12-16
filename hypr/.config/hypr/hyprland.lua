-- Learn how to configure Hyprland: https://wiki.hypr.land/Configuring/Start/

-- Omarchy's bootstrap keeps path setup out of this user config.
dofile((os.getenv("OMARCHY_PATH") or "/usr/share/omarchy") .. "/default/hypr/bootstrap.lua")

-- Disable all Omarchy default bindings. Add your own in hypr/bindings.lua.
-- omarchy_default_bindings = false
--
-- Or disable only bindings for Omarchy's preinstalled apps/web apps while
-- keeping core window-manager bindings:
-- omarchy_preinstalled_bindings = false
--
-- Disable Omarchy's default touchpad gestures. Add your own in hypr/input.lua.
-- omarchy_default_gestures = false

-- Load Omarchy defaults.
require("default.hypr.omarchy")

-- Put your personal overrides in these files. They're loaded after Omarchy's
-- defaults so package updates can improve the defaults without rewriting your
-- ~/.config/hypr files.
require("hypr.monitors")
require("hypr.input")
require("hypr.bindings")
require("hypr.looknfeel")
require("hypr.autostart")
require("default.hypr.require_optional").module("hypr.animations")

-- Toggle config flags dynamically.
require("default.hypr.toggles")

-- Stronger blur while the Glassy window mode is on (after toggles so it wins).
require("hypr.glassy")

-- Add any other personal Hyprland configuration below.
-- o.window("qemu", { workspace = "5" })

-- Machine-local override (untracked in dotfiles git repository)
require("default.hypr.require_optional").module("hypr.local")

-- Ephemeral live preview override written only while fecavmi.hypr-look is open
local _look_preview = "/tmp/hypr-look-preview-" .. (os.getenv("USER") or "") .. ".lua"
local _lp = io.open(_look_preview, "r")
if _lp then _lp:close(); dofile(_look_preview) end
