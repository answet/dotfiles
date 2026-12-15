-- colors.lua lo genera theme-switch desde el theme activo. Si todavía no
-- existe (instalación nueva), se usan grises para no romper la config.
local ok, colors = pcall(require, "colors")
if not ok then
	colors = { color0 = "rgba(30,30,30,1.0)", color2 = "rgba(150,150,150,1.0)" }
end

hl.config({

  general = {
    gaps_in = 2,
    gaps_out = 10,

    border_size = 2,

    col = {
      active_border = colors.color2,
      inactive_border = colors.color0,
    },

    resize_on_border = false,

    allow_tearing = false,
  },

  decoration = {
    rounding = 10,
    rounding_power = 2,

    active_opacity = 1.0,
    inactive_opacity = 1.0,

    -- Blur: solo se nota en superficies translúcidas (el modo glass
    -- de quickshell vía layer_rule en windowrules.lua).
    blur = {
      enabled = true,
      size = 9,
      passes = 3,
      noise = 0.015,
      contrast = 0.95,
      brightness = 0.85,
      vibrancy = 0.25,
      vibrancy_darkness = 0.2,
      popups = true,
    },
  },

  animations = {
    enabled = true,
  },

  input = {
    kb_layout  = "us",
    kb_variant = "",
    kb_model   = "",
    kb_options = "",
    kb_rules   = "",

    follow_mouse = 1,

    sensitivity = 0, -- -1.0 - 1.0, 0 means no modification.

    accel_profile = "flat",
  },

  misc = {
    disable_hyprland_logo = true,
    force_default_wallpaper = 0,
  },
})
