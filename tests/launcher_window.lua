local place = dofile(os.getenv("ARGVUS_LAUNCHER_WINDOW_MODULE"))
local monitor = { reserved = { top = 26.0, right = 0.0, bottom = 0.0, left = 0.0 } }
local rule
hl = {
  get_active_monitor = function()
    return monitor
  end,
  window_rule = function(spec)
    rule = spec
  end,
}

place("top")
assert(rule.name == "argvus-launcher-tui-window")
assert(rule.match.class == "^argvus-launcher-tui$")
assert(rule.float == true and rule.pin == true and rule.maximize == false)
assert(rule.size == nil, "Kitty owns the size")
assert(rule.move == "((monitor_w-window_w)/2) 66", rule.move)
assert(rule.animation == "slide top")

monitor.reserved = { top = 0.0, right = 0.0, bottom = 50.0, left = 0.0 }
place("bottom")
assert(rule.move == "((monitor_w-window_w)/2) (monitor_h-window_h-90)", rule.move)
assert(rule.animation == "slide bottom")

-- The first configuration pass runs before any monitor exists.
monitor = nil
place("top")
assert(rule.move == "((monitor_w-window_w)/2) 40", rule.move)

assert(not pcall(place, "left"))
print("launcher window assertions passed")
