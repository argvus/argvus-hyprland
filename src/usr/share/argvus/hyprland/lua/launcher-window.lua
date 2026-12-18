-- Window rule of the ARGVUS Launcher TUI.
-- The window opens centered next to the taskbar, slides from that edge (and back
-- to it on close) and stays visible on every workspace. Kitty chooses its size
-- from its initial grid (115 by 25 cells), so no size is set here.

-- Distance in pixels between the taskbar and the launcher.
local TASKBAR_DISTANCE = 40

local function reserved_area(edge)
  local monitor = hl.get_active_monitor()
  local reserved = monitor and monitor.reserved
  if type(reserved) ~= "table" then
    return 0
  end
  return math.floor(tonumber(reserved[edge]) or 0)
end

-- Declares the rule for the taskbar edge ("top" or "bottom"). Declaring it again
-- replaces the previous one, because the rule is named. `argvus launcher` calls
-- this before opening the window: the taskbar can change edge, height or monitor
-- without a configuration reload.
return function(edge)
  assert(edge == "top" or edge == "bottom", "invalid taskbar edge")
  local offset = reserved_area(edge) + TASKBAR_DISTANCE
  local vertical = edge == "top" and tostring(offset) or ("(monitor_h-window_h-" .. offset .. ")")
  hl.window_rule({
    name = "argvus-launcher-tui-window",
    match = { class = "^argvus-launcher-tui$" },
    float = true,
    maximize = false,
    pin = true,
    move = "((monitor_w-window_w)/2) " .. vertical,
    animation = "slide " .. edge,
  })
end
