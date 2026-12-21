local rule
hl = {
  window_rule = function(spec)
    rule = spec
  end,
}

dofile(os.getenv("ARGVUS_LAUNCHER_WINDOW_MODULE"))
assert(rule.name == "argvus-launcher-tui-window")
assert(rule.match.class == "^argvus-launcher-tui$")
assert(rule.float == true and rule.pin == true and rule.maximize == false)
assert(rule.move == "0 0" and rule.size == "monitor_w monitor_h", "covers the monitor")
assert(rule.border_size == 0 and rule.rounding == 0 and rule.no_shadow == true)
assert(rule.animation == "fade")
print("launcher window assertions passed")
