-- Keep only your personal input overrides here. Uncommented settings below
-- replace Omarchy's defaults.

-- Keyboard layout and options.
-- See https://wiki.hypr.land/Configuring/Basics/Variables/#input
hl.config({
  input = {
    kb_layout = "us(intl)+fixgrave",
    kb_variant = "",
    kb_model = "pc105",
    kb_options = "compose:caps,shift:both_capslock_cancel",
  },
})

-- App-specific touchpad scroll speeds.
-- o.window("(Alacritty|kitty|foot)", { scroll_touchpad = 1.5 })
-- o.window("com.mitchellh.ghostty", { scroll_touchpad = 0.2 })

-- Enable touchpad gestures for changing workspaces.
-- See https://wiki.hypr.land/Configuring/Advanced-and-Cool/Gestures/
-- hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })

-- Enable touchpad gestures for moving focus (helpful on scrolling layout).
-- hl.gesture({ fingers = 3, direction = "left", action = function() hl.dispatch(hl.dsp.focus({ direction = "l" })) end })
-- hl.gesture({ fingers = 3, direction = "right", action = function() hl.dispatch(hl.dsp.focus({ direction = "r" })) end })

-- Three-finger swipe through workspaces with workspace 0 sitting before 1:
-- Omarchy's default "r-1" jumps from 1 to 10, skipping the named `zero`
-- workspace (Super + `). Everything else keeps the stock relative step.
hl.gesture({ fingers = 3, direction = "left", action = "unset" })
hl.gesture({ fingers = 3, direction = "right", action = "unset" })
hl.gesture({ fingers = 3, direction = "left", action = function()
  local ws = hl.get_active_workspace()
  if ws and ws.name == "zero" then
    o.workspaces.focus(10)()
  elseif ws and ws.id > 0 and (ws.id - 1) % 10 == 0 then
    hl.dispatch(hl.dsp.focus({ workspace = "name:zero" }))
  else
    hl.dispatch(hl.dsp.focus({ workspace = "r-1" }))
  end
end })
hl.gesture({ fingers = 3, direction = "right", action = function()
  local ws = hl.get_active_workspace()
  if ws and ws.name == "zero" then
    o.workspaces.focus(1)()
  else
    hl.dispatch(hl.dsp.focus({ workspace = "r+1" }))
  end
end })
