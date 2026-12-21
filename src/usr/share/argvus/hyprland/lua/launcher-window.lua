-- Window rule of the ARGVUS Launcher TUI.
-- The Kitty window covers the whole monitor and is transparent: Hyprland blurs
-- everything behind it, and the TUI draws its own centered panel. The window has
-- no border, shadow or rounding, because the panel draws its own frame. It stays
-- visible on every workspace. The taskbar, a layer above windows, stays sharp.
hl.window_rule({
  name = "argvus-launcher-tui-window",
  match = { class = "^argvus-launcher-tui$" },
  float = true,
  maximize = false,
  pin = true,
  move = "0 0",
  size = "monitor_w monitor_h",
  border_size = 0,
  rounding = 0,
  no_shadow = true,
  animation = "fade",
})
