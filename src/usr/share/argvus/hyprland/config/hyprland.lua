-- ===================================
--  Hyprland 0.57+
--  Author: William C. Canin
-- ===================================

-- Theme loader ------------------------------------------------------------------------------------
local _home = os.getenv("HOME") or ""
local _config_home = os.getenv("ARGVUS_CONFIG_HOME") or os.getenv("XDG_CONFIG_HOME") or (_home .. "/.config")
local _system_config = os.getenv("ARGVUS_SYSTEM_CONFIG") or "/usr/share/argvus"
local _debug_session = os.getenv("ARGVUS_DEBUG") == "1"
local _state_home = _config_home .. "/argvus"
local _data_home = _state_home .. "/data"
local _xdg_state_home = os.getenv("XDG_STATE_HOME") or (_home .. "/.local/state")
local _generated_config = _data_home .. "/generated"

local function _path_exists(path)
  local file = io.open(path, "r")
  if file then
    file:close()
    return true
  end
  return false
end

local function _first_existing(paths)
  for _, path in ipairs(paths) do
    if _path_exists(path) then
      return path
    end
  end
  return paths[1]
end

-- A broken user override must not stop the rest of the configuration from
-- loading, so the error is reported and the remaining files still load.
local function _load_user_override(relative_path)
  local path = _data_home .. "/hypr/" .. relative_path
  if _path_exists(path) then
    local ok, err = pcall(dofile, path)
    if not ok then
      print("ARGVUS: ignoring invalid user override " .. path .. ": " .. tostring(err))
    end
  end
end

local function _read_first_line(paths)
  for _, path in ipairs(paths) do
    local file = io.open(path, "r")
    if file then
      local line = file:read("*l")
      file:close()
      if line and line ~= "" then
        return line
      end
    end
  end
  return nil
end

local function _load_generated_table(relative_path)
  local path = _generated_config .. "/" .. relative_path
  if not _path_exists(path) then
    return nil
  end
  local ok, value = pcall(dofile, path)
  if ok and type(value) == "table" then
    return value
  end
  print("ARGVUS: ignoring invalid generated config: " .. path)
  return nil
end

-- Keybinding overrides are intentionally sparse: the packaged calls below are
-- the defaults, while this table contains only user differences. Invalid or
-- missing generated state therefore leaves the packaged defaults untouched.
local _keybinding_overrides = _load_generated_table("hypr/keybindings.lua") or {}
local function _argvus_bind(id, default_keys, action, options)
  local override = _keybinding_overrides[id]
  if override and override.enabled == false then
    return
  end
  local keys = (override and type(override.keys) == "string" and override.keys) or default_keys
  hl.bind(keys, action, options)
end

-- Font state is a config.json projection. Keep the legacy root fallback only
-- for profiles that have not run argvus-config migration yet.
local _font_state_path = _first_existing({
  _generated_config .. "/fonts.conf",
  _state_home .. "/fonts.conf",
})
local function _projected_font_state_value(key, fallback)
  local file = io.open(_font_state_path, "r")
  if file then
    for line in file:lines() do
      local candidate_key, value = line:match("^%s*([^=#]+)%s*=%s*(.-)%s*$")
      if candidate_key == key and value and value ~= "" then
        file:close()
        return value
      end
    end
    file:close()
  end
  return fallback
end

local _argvus_font_family =
  _projected_font_state_value("system_family", _projected_font_state_value("default_family", "IBM Plex Mono"))
local _argvus_font_size = tonumber(
  _projected_font_state_value("system_size", _projected_font_state_value("default_size", "13"))
) or 13

local _argvus_input = {
  kb_layout = "br,us",
  kb_variant = "abnt2",
  kb_options = "grp:alt_shift_toggle",
}

local _generated_input = _load_generated_table("hypr/input.lua")
if _generated_input then
  for key, value in pairs(_generated_input) do
    if type(key) == "string" and type(value) == "string" then
      _argvus_input[key] = value
    end
  end
end

local _argvus_input_settings = _load_generated_table("hypr/input-settings.lua") or {}
local _argvus_touchpad_settings = _argvus_input_settings.touchpad or {}

local function _input_bool(table, key, fallback)
  local value = table[key]
  if type(value) == "boolean" then
    return value
  end
  return fallback
end

-- Default applications (written by ARGVUS Control Center Apps) --------------------------------------
local _defaults_fallback = {
  terminal = "argvus-terminal",
  file_manager = "argvus --spf",
  text_editor = "mousepad",
  terminal_editor = "vim",
  browser = "xdg-open",
  image_viewer = "argvus-viewer",
  pdf_viewer = "argvus-viewer",
  video_player = "mpv",
  audio_player = "audacious",
  archive = "xarchiver",
  launcher = "argvus",
}

local _default_values = {}
local _reads_defaults = false
local function _get_default(category)
  -- Resolve the values file once, then serve cached lookups.
  if not _reads_defaults then
    _reads_defaults = true
    local path = _first_existing({
      _state_home .. "/data/control-center/defaults.json",
      _config_home .. "/argvus/defaults.json",
      _xdg_state_home .. "/argvus/defaults.json",
      _system_config .. "/defaults.json",
    })
    local file = io.open(path)
    if file then
      for _line in file:lines() do
        local key, value = _line:match('^%s*"([%w_]+)"%s*:%s*"([^"]*)"')
        if key and value ~= "" then
          _default_values[key] = value
        end
      end
      file:close()
    end
  end
  return _default_values[category] or _defaults_fallback[category]
end

-- The active theme is a config.json projection that lives under `data/`. Every
-- writer (the theme transaction, argvus-config project) emits `data/`, so reading the
-- legacy root first made this file resolve Sticky for every session that had
-- run the migration. Keep the root as a read-only fallback for profiles that
-- have not migrated yet.
local _theme_name = "argvus-dark"
local _active_theme = _read_first_line({
  _data_home .. "/.active-theme",
  _state_home .. "/.active-theme",
  _config_home .. "/.active-theme",
})
if _active_theme then
  _theme_name = _active_theme
end

-- Sticky/Spaced is independent of the theme (`/layout/variant`, owned by
-- mode-switch.sh/argvus-config apply-mode): `_theme_name` no longer carries a
-- `-spaced` suffix. The paired `<theme>-spaced` asset directory only differs
-- from `<theme>` in rounding/gaps (never color), so pick the on-disk variant
-- by the current mode instead of by the theme name.
-- Runtime values that argvus-config projects into hypr/state.lua. A missing or
-- invalid file falls back to the defaults used when no value is known, and the
-- fallback is reported: the user's layout, accent and effects are not applied
-- until the projection runs again (`argvus config project`).
local _hypr_state = {}
if _path_exists(_generated_config .. "/hypr/state.lua") then
  _hypr_state = _load_generated_table("hypr/state.lua") or {}
else
  print("ARGVUS: hypr/state.lua is missing; run `argvus config project`. Using default layout, accent and effects.")
end
local _layout_variant = (_hypr_state.layout_variant == "spaced" or _hypr_state.layout_variant == "float") and "spaced"
  or "sticky"
-- Background of the loading splash for the active theme. Hyprland shows it between the
-- login handoff surface and the session overlay, so the output keeps one color.
local _splash_background = "rgb(16, 18, 24)"
if type(_hypr_state.background_color) == "string" and _hypr_state.background_color:match("^rgb%(%x%x%x%x%x%x%)$") then
  _splash_background = _hypr_state.background_color
end
local _theme_asset_name = _theme_name:gsub("%-float$", "-spaced")
if _layout_variant == "spaced" and not _theme_name:match("%-spaced$") and not _theme_name:match("%-float$") then
  _theme_asset_name = _theme_name .. "-spaced"
end

-- The theme build (`argvus theme`) has the colours of the active theme and
-- accent and the geometry of the layout. Its `build.toml` names the theme it
-- was rendered for; a build of another theme is never used.
local function _theme_build_file(relative)
  local build = _generated_config .. "/theme/current"
  local file = io.open(build .. "/build.toml", "r")
  if not file then
    return nil
  end
  local text = "\n" .. file:read("*a")
  file:close()
  local built_theme = text:match('\ntheme = "([^"]+)"')
  if not built_theme then
    return nil
  end
  if text:match('\nvariant = "spaced"') or text:match('\nvariant = "float"') then
    built_theme = built_theme .. "-spaced"
  end
  if built_theme ~= _theme_asset_name then
    return nil
  end
  return build .. "/" .. relative
end

-- The colours of the ARGVUS Dark theme, until the session's first theme switch
-- renders a build (`argvus theme-switch`, which also runs at login).
local _default_theme = {
  border_active = "rgba(3590bdff)",
  border_inactive = "rgba(333647ff)",
  groupbar_active = "rgba(3590bdff)",
  groupbar_inactive = "rgba(333647cc)",
  shadow_color = 0xcc000000,
  shadow_color_inactive = 0x66111316,
  rounding = 0,
  rounding_power = 1,
  gaps_in = 1,
  gaps_out = 1,
  border_size = 1,
}
local _built_theme = _theme_build_file("hypr/theme.lua")
local theme = _default_theme
if _built_theme then
  local _loaded, _table = pcall(dofile, _built_theme)
  if _loaded and type(_table) == "table" then
    theme = _table
  else
    print("ARGVUS: " .. _built_theme .. " could not be loaded; using the ARGVUS Dark colours.")
  end
end

-- Window spacing is also a mode reset. A theme may declare another value,
-- but Sticky and Spaced both start from the ARGVUS mode contract.
theme.gaps_in = _layout_variant == "spaced" and 10 or 2

-- Theme files own the active border color. A manual accent is the only
-- exception, and is opt-in in canonical config.json; the legacy accent file
-- is not enough to distinguish a theme default from a user override.
local _accent_custom = _hypr_state.accent_custom == true
if _accent_custom then
  local _accent_line = _read_first_line({
    _data_home .. "/.accent-color",
    _state_home .. "/.accent-color",
    _config_home .. "/.accent-color",
  })
  if _accent_line then
    local _line = _accent_line:lower():gsub("^%s+", ""):gsub("%s+$", ""):gsub("#", "")
    if _line:match("^[0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f]$") then
      theme.border_active = "rgba(" .. _line .. "ff)"
      theme.groupbar_active = "rgba(" .. _line .. "ff)"
    end
  end
end

-- Window spacing is projected from /layout into data/.spaces by
-- argvus-config project. Prefer that copy so a manual layout.json edit reaches
-- the compositor instead of silently falling back to the mode heuristic.
local _spaces_path = _first_existing({
  _data_home .. "/.spaces",
  _state_home .. "/.spaces",
  _config_home .. "/.spaces",
})
local _spaces_file = io.open(_spaces_path)
local _spaces_taskbar_top = _layout_variant == "spaced" and 18 or 0
local _spaces_taskbar_left = _spaces_taskbar_top
local _spaces_taskbar_right = _spaces_taskbar_top
local _spaces_taskbar_bottom = _layout_variant == "spaced" and 18 or 2
local _spaces_taskbar_pos = "top"
local _spaces_taskbar_legacy
local _spaces_gaps_out_top = _layout_variant == "spaced" and 18 or 0
local _spaces_gaps_out_left = _spaces_gaps_out_top
local _spaces_gaps_out_right = _spaces_gaps_out_top
local _spaces_gaps_out_bottom = _spaces_gaps_out_top
local _spaces_gaps_out_legacy
local _spaces_taskbar_top_set = false
local _spaces_taskbar_left_set = false
local _spaces_taskbar_right_set = false
local _spaces_taskbar_bottom_set = false
local _spaces_gaps_out_top_set = false
local _spaces_gaps_out_left_set = false
local _spaces_gaps_out_right_set = false
local _spaces_gaps_out_bottom_set = false
if _spaces_file then
  for _line in _spaces_file:lines() do
    local _key, _val = _line:match("^([%w_]+)=(%d+)$")
    if _key == "gaps_in" then
      theme.gaps_in = tonumber(_val)
    end
    if _key == "gaps_out" then
      _spaces_gaps_out_legacy = tonumber(_val)
    end
    if _key == "gaps_out_top" then
      _spaces_gaps_out_top = tonumber(_val)
      _spaces_gaps_out_top_set = true
    end
    if _key == "gaps_out_left" then
      _spaces_gaps_out_left = tonumber(_val)
      _spaces_gaps_out_left_set = true
    end
    if _key == "gaps_out_right" then
      _spaces_gaps_out_right = tonumber(_val)
      _spaces_gaps_out_right_set = true
    end
    if _key == "gaps_out_bottom" then
      _spaces_gaps_out_bottom = tonumber(_val)
      _spaces_gaps_out_bottom_set = true
    end
    if _key == "taskbar" then
      _spaces_taskbar_legacy = tonumber(_val)
    end
    if _key == "taskbar_top" then
      _spaces_taskbar_top = tonumber(_val)
      _spaces_taskbar_top_set = true
    end
    if _key == "taskbar_left" then
      _spaces_taskbar_left = tonumber(_val)
      _spaces_taskbar_left_set = true
    end
    if _key == "taskbar_right" then
      _spaces_taskbar_right = tonumber(_val)
      _spaces_taskbar_right_set = true
    end
    if _key == "taskbar_bottom" then
      _spaces_taskbar_bottom = tonumber(_val)
      _spaces_taskbar_bottom_set = true
    end
    local _pos_key, _pos_val = _line:match("^([%w_]+)=([%a]+)$")
    if _pos_key == "taskbar_pos" and (_pos_val == "top" or _pos_val == "bottom") then
      _spaces_taskbar_pos = _pos_val
    end
  end
  _spaces_file:close()
end

if _spaces_taskbar_legacy then
  if not _spaces_taskbar_top_set then
    _spaces_taskbar_top = _spaces_taskbar_legacy
  end
  if not _spaces_taskbar_left_set then
    _spaces_taskbar_left = _spaces_taskbar_legacy
  end
  if not _spaces_taskbar_right_set then
    _spaces_taskbar_right = _spaces_taskbar_legacy
  end
  if not _spaces_taskbar_bottom_set then
    _spaces_taskbar_bottom = _spaces_taskbar_legacy
  end
end

if _spaces_gaps_out_legacy then
  if not _spaces_gaps_out_top_set then
    _spaces_gaps_out_top = _spaces_gaps_out_legacy
  end
  if not _spaces_gaps_out_left_set then
    _spaces_gaps_out_left = _spaces_gaps_out_legacy
  end
  if not _spaces_gaps_out_right_set then
    _spaces_gaps_out_right = _spaces_gaps_out_legacy
  end
  if not _spaces_gaps_out_bottom_set then
    _spaces_gaps_out_bottom = _spaces_gaps_out_legacy
  end
end

-- spaces-switch.sh materializes this derived file before startup/reload. Lua
-- consumes it so startup and Apply use exactly the same effective geometry.
local _effective_spaces_path = _generated_config .. "/spaces-effective.conf"
local _effective_spaces_file = io.open(_effective_spaces_path)
local _spaces_effective_top
local _spaces_effective_right
local _spaces_effective_bottom
local _spaces_effective_left
if _effective_spaces_file then
  for _line in _effective_spaces_file:lines() do
    local _key, _val = _line:match("^([%w_]+)=(%d+)$")
    if _key == "effective_top" then
      _spaces_effective_top = tonumber(_val)
    end
    if _key == "effective_right" then
      _spaces_effective_right = tonumber(_val)
    end
    if _key == "effective_bottom" then
      _spaces_effective_bottom = tonumber(_val)
    end
    if _key == "effective_left" then
      _spaces_effective_left = tonumber(_val)
    end
  end
  _effective_spaces_file:close()
end

-- Bootstrap normally creates the generated file. Keep a deterministic
-- fallback for a direct compositor start before the first session prepare.
if
  not _spaces_effective_top
  or not _spaces_effective_right
  or not _spaces_effective_bottom
  or not _spaces_effective_left
then
  _spaces_effective_top = _spaces_gaps_out_top
  _spaces_effective_right = _spaces_gaps_out_right
  _spaces_effective_bottom = _spaces_gaps_out_bottom
  _spaces_effective_left = _spaces_gaps_out_left
  if _spaces_taskbar_pos == "top" then
    _spaces_effective_top = math.max(0, _spaces_gaps_out_top - _spaces_taskbar_bottom)
  elseif _spaces_taskbar_pos == "bottom" then
    _spaces_effective_bottom = math.max(0, _spaces_gaps_out_bottom - _spaces_taskbar_top)
  end
end

theme.gaps_out = {
  top = _spaces_effective_top,
  right = _spaces_effective_right,
  bottom = _spaces_effective_bottom,
  left = _spaces_effective_left,
}

-- Border rounding/thickness follow /layout through data/.borders for the same
-- reason as .spaces: the projection is authoritative, not the theme suffix.
local _borders_path = _first_existing({
  _data_home .. "/.borders",
  _state_home .. "/.borders",
  _config_home .. "/.borders",
})
local _borders_file = io.open(_borders_path)
local _borders_rounded = _layout_variant == "spaced" and 1 or 0
local _borders_rounding = _layout_variant == "spaced" and 4 or 0
local _borders_thickness = 1
if _borders_file then
  for _line in _borders_file:lines() do
    local _key, _val = _line:match("^([%w_]+)=(%d+)$")
    if _key == "rounded" then
      _borders_rounded = tonumber(_val)
    end
    if _key == "rounding" then
      _borders_rounding = tonumber(_val)
    end
    if _key == "thickness" then
      _borders_thickness = tonumber(_val)
    end
  end
  _borders_file:close()
end

-- A disabled Rounded switch deliberately makes window corners straight. The
-- configured value is retained so enabling it again restores that value.
if _borders_rounded == 1 then
  theme.rounding = math.min(math.max(_borders_rounding, 2), 10)
else
  theme.rounding = 0
end
theme.border_size = math.min(math.max(_borders_thickness, 0), 10)

-- Virtual machine compatibility -------------------------------------------------------------------
-- argvus-config decides virtual machine state (ARGVUS_VIRTUALIZATION first, then
-- systemd-detect-virt) and projects it into hypr/state.lua. It reports "none" on
-- physical hardware as false. Virtual machines use software rendering but keep every
-- effect (animations, transparency, blur, shadows) enabled unless the user turns it off.
-- The compositor spawns no process while loading.
local _is_vm = _hypr_state.virtual_machine == true
local _legacy_effects_state = _read_first_line({
  _data_home .. "/state/effects",
  _state_home .. "/state/effects",
  _state_home .. "/effects",
})
local function _component_enabled(component)
  local state = _read_first_line({
    _data_home .. "/state/" .. component,
    _state_home .. "/state/" .. component,
    _state_home .. "/" .. component,
  }) or _legacy_effects_state
  -- Every effect is on by default, on virtual machines too; only an explicit "disabled" turns it off.
  return state ~= "disabled"
end
-- Effective effect values projected from the canonical document into hypr/state.lua.
local function _effect_state(key)
  local effects = _hypr_state.effects
  return effects and effects[key]
end
-- The canonical /effects flags decide first (they are what `argvus effects-toggle` writes).
-- The legacy state files and the low-power default only answer when the flag is absent.
local function _effect_flag(key, component)
  local flag = _effect_state(key)
  if type(flag) == "boolean" then
    return flag
  end
  return _component_enabled(component)
end
local _animations_enabled = _effect_flag("animations", "animations")
local _blur_default = _effect_flag("blur_global_enabled", "blur")
local _blur_enabled = _blur_default

-- Hyprland decoration:blur parameters, read as-is from effects.blur_* in config.json.
-- Each value is clamped to the range the schema accepts; a missing or invalid value
-- falls back to the default written by argvus-config.
local function _blur_number(key, minimum, maximum, fallback)
  local raw = _effect_state(key)
  local value = raw ~= nil and tonumber(raw) or nil
  if not value or value ~= value or value == math.huge or value == -math.huge then
    return fallback
  end
  return math.min(math.max(value, minimum), maximum)
end
local _blur_settings = {
  size = math.floor(_blur_number("blur_size", 1, 64, 6)),
  passes = math.floor(_blur_number("blur_passes", 1, 8, 2)),
  brightness = _blur_number("blur_brightness", 0, 2, 1),
  noise = _blur_number("blur_noise", 0, 1, 0),
  contrast = _blur_number("blur_contrast", 0, 2, 0.9),
  vibrancy = _blur_number("blur_vibrancy", 0, 1, 0.1),
  vibrancy_darkness = _blur_number("blur_vibrancy_darkness", 0, 1, 0),
}

-- Window shadow (decoration:shadow) parameters, read from effects.shadow_* in config.json.
-- An empty shadow_color follows the accent of the active theme with a 99 alpha; a
-- RRGGBBAA value from the Control Center is used as written. Hyprland takes colours
-- as rgba(RRGGBBAA), so the hex digits are always wrapped here.
local _accent_hex = theme.border_active and theme.border_active:match("rgba%((%x%x%x%x%x%x)") or "3590bd"
local _shadow_color_setting = _effect_state("shadow_color")
local _shadow_settings = {
  enabled = _effect_state("shadow_enabled") == true,
  sharp = _effect_state("shadow_sharp") == true,
  range = math.floor(_blur_number("shadow_range", 0, 100, 6)),
  render_power = math.floor(_blur_number("shadow_render_power", 1, 4, 4)),
  offset_x = math.floor(_blur_number("shadow_offset_x", -100, 100, 0)),
  offset_y = math.floor(_blur_number("shadow_offset_y", -100, 100, 0)),
  scale = _blur_number("shadow_scale", 0, 1, 1),
  color = "rgba("
    .. ((type(_shadow_color_setting) == "string" and _shadow_color_setting:match("^%x%x%x%x%x%x%x%x$")) or (_accent_hex .. "99"))
    .. ")",
}

local _theme_effects_path = _first_existing({
  _data_home .. "/state/effects/" .. _theme_name .. ".conf",
  _state_home .. "/state/effects/" .. _theme_name .. ".conf",
})
local function _theme_effect_value(key, fallback)
  local file = io.open(_theme_effects_path, "r")
  if not file then
    return fallback
  end
  local value = fallback
  for line in file:lines() do
    local candidate, raw = line:match("^([%w%-]+%.[%w%-]+)=(%d+)$")
    if candidate == key then
      local parsed = tonumber(raw)
      if parsed then
        value = math.min(math.max(parsed, 0), 100)
      end
    end
  end
  file:close()
  return value
end

local function _theme_effect_enabled(key, fallback)
  local file = io.open(_theme_effects_path, "r")
  if not file then
    return fallback
  end
  for line in file:lines() do
    local name, value = line:match("^([^=]+)=(%S+)$")
    if name == key .. ".enabled" then
      file:close()
      return value == "enabled"
    end
  end
  file:close()
  return fallback
end

-- ARGVUS never applies compositor opacity. Dimming is produced by exactly two
-- mechanisms: transparency, where the client renders its own background with
-- alpha derived from /effects/transparency_*, and blur, where the compositor
-- blurs whatever sits behind the surface. Hyprland opacity multipliers scale
-- the whole surface including its content, which is a different visual and
-- makes the Control Center settings disagree with what is actually rendered.
-- The terminal follows the same contract: argvus-terminal reads
-- /effects/transparency_terminal_* and writes the Kitty background_opacity
-- itself, so the compositor has nothing to dim there.

if _is_vm then
  hl.env("LIBGL_ALWAYS_SOFTWARE", "1")
  hl.env("ARGVUS_LOW_POWER", "1")
end

-- Monitor -----------------------------------------------------------------------------------------
-- Default fallback: any monitor, preferred mode, auto position, scale 1.
-- Generated state from argvus-display may override this.
hl.monitor({
  output = "", -- "" = any monitor
  mode = "preferred", -- "preferred" = any mode
  position = "auto", -- "auto" = automatic
  scale = 1,
})

-- Generated monitor state (projected by argvus-config from /displays)
local _generated_monitors = _generated_config .. "/hypr/monitors.lua"
if _path_exists(_generated_monitors) then
  local _ok, _err = pcall(dofile, _generated_monitors)
  if not _ok then
    print("ARGVUS: ignoring invalid generated monitor config: " .. tostring(_err))
  end
end

-- Environment variables ---------------------------------------------------------------------------

-- Cursor size
hl.env("HYPRCURSOR_SIZE", "24")
hl.env("XCURSOR_SIZE", "24")
-- Forces Qt apps to use Kvantum as their theme engine
-- hl.env("QT_STYLE_OVERRIDE", "kvantum")
-- Use qt6ct to configure Qt (font, icons, style)
hl.env("QT_QPA_PLATFORMTHEME", "qt6ct")
-- Use Hyprland's Qt Quick Controls style for Hypr* Qt/QML apps
hl.env("QT_QUICK_CONTROLS_STYLE", "org.hyprland.style")
-- Forces Firefox to run natively on Wayland
hl.env("MOZ_ENABLE_WAYLAND", "1")
-- XDGs
hl.env("XDG_CURRENT_DESKTOP", "Hyprland")
hl.env("XDG_SESSION_TYPE", "wayland")
hl.env("XDG_SESSION_DESKTOP", "Hyprland")
-- This file is re-evaluated on every hyprctl reload (theme switches trigger one), and the
-- compositor keeps the value between evaluations. Entries are deduplicated so XDG_CONFIG_DIRS
-- stays bounded instead of gaining the ARGVUS block again on each reload.
local _argvus_config_dirs = {
  _system_config .. "/portal/config",
  _system_config .. "/appearance/config",
  _system_config .. "/app-profiles/config",
  _system_config .. "/terminal/config",
  _system_config .. "/launcher/config",
  _system_config .. "/notifications/config",
  _system_config .. "/network/config",
  _system_config .. "/control-panel/config",
  _system_config .. "/taskbar/config",
  _system_config,
}

local function _merge_config_dirs(inherited)
  local seen, merged = {}, {}
  local function add(dir)
    if dir ~= "" and not seen[dir] then
      seen[dir] = true
      merged[#merged + 1] = dir
    end
  end
  for _, dir in ipairs(_argvus_config_dirs) do
    add(dir)
  end
  for dir in string.gmatch(inherited .. ":", "([^:]*):") do
    add(dir)
  end
  return table.concat(merged, ":")
end

hl.env("XDG_CONFIG_DIRS", _merge_config_dirs(os.getenv("XDG_CONFIG_DIRS") or "/etc/xdg"))
local _active_theme_for_yazi = _read_first_line({
  _data_home .. "/.active-theme",
  _state_home .. "/.active-theme",
  _system_config .. "/argvus/.active-theme",
}) or "argvus-dark"
local _native_yazi_config = _config_home .. "/yazi"
local _argvus_yazi_config = _data_home .. "/yazi"
local _yazi_config_home = _system_config .. "/app-profiles/config/yazi"
if _path_exists(_native_yazi_config .. "/flavors/" .. _active_theme_for_yazi .. ".yazi/flavor.toml") then
  _yazi_config_home = _native_yazi_config
elseif _path_exists(_argvus_yazi_config .. "/flavors/" .. _active_theme_for_yazi .. ".yazi/flavor.toml") then
  _yazi_config_home = _data_home .. "/yazi"
end
hl.env("YAZI_CONFIG_HOME", _yazi_config_home)
-- Theme
-- hl.env("GTK2_RC_FILES", "/dev/null")
-- hl.env("GTK_THEME", "Hyprland-Dark-Teal")

-- Variables ---------------------------------------------------------------------------------------
local mod = "SUPER"
local _terminal_bin = _get_default("terminal")
-- Keep explicit config paths for terminals that do not read Argvus' per-user tree.
local terminal
if _terminal_bin == "kitty" then
  terminal = "kitty"
elseif _terminal_bin == "argvus-terminal" then
  terminal = "argvus terminal"
elseif _terminal_bin == "foot" then
  -- Legacy sessions may still select foot, which ARGVUS no longer ships.
  -- Map it to kitty so the binding does not target a missing binary.
  terminal = "kitty"
else
  terminal = _terminal_bin
end
-- Default File Manager: the state may hold a TUI (runs in the terminal) or a
-- GUI file manager. TUI ones launch through the terminal like the old spf.
local _tui_file_managers = {
  ["argvus --spf"] = true,
  ["argvus --yazy"] = true,
  ["argvus --yazi"] = true,
  spf = true,
  superfile = true,
  yazi = true,
  ranger = true,
  lf = true,
  joshuto = true,
  broot = true,
  mc = true,
  nnn = true,
}
local _argvus_file_manager_wrappers = {
  spf = "argvus --spf",
  superfile = "argvus --spf",
  yazi = "argvus --yazy",
}
local _file_manager_bin = _get_default("file_manager")
local _file_manager_cmd = _argvus_file_manager_wrappers[_file_manager_bin] or _file_manager_bin
local file_manager
if _tui_file_managers[_file_manager_cmd] then
  file_manager = "argvus tui-terminal --class argvus-file-manager -- " .. _file_manager_cmd
else
  file_manager = _file_manager_cmd
end

-- Global configuration ----------------------------------------------------------------------------
hl.config({
  general = {
    gaps_in = theme.gaps_in,
    gaps_out = theme.gaps_out,
    border_size = theme.border_size,

    col = {
      active_border = theme.border_active,
      inactive_border = theme.border_inactive,
    },
    layout = "dwindle",
    allow_tearing = false,
  },

  group = {
    merge_groups_on_drag = true,
    col = {
      border_active = theme.border_active,
      border_inactive = theme.border_inactive,
      border_locked_active = theme.border_active,
      border_locked_inactive = theme.border_inactive,
    },

    groupbar = {
      enabled = true,
      font_family = _argvus_font_family,
      font_size = _argvus_font_size,
      render_titles = false,
      text_color = "rgba(ffffffff)",
      col = {
        active = theme.groupbar_active,
        inactive = theme.groupbar_inactive,
        locked_active = theme.groupbar_active,
        locked_inactive = theme.groupbar_inactive,
      },
    },
  },

  decoration = {
    -- Hyprland >= 0.57 is enforced by the package dependency. The global
    -- animations switch suppresses wobble without losing the user's choice.
    wobble = {
      enabled = _animations_enabled and _effect_state("wobble_enabled") == true,
      stiffness = _blur_number("wobble_stiffness", 0.0001, 1000, 100),
      damping = _blur_number("wobble_damping", 0, 1000, 10),
      mass = _blur_number("wobble_mass", 0.0001, 1000, 1),
      intensity = _blur_number("wobble_intensity", 0, 2, 1),
      mesh = math.floor(_blur_number("wobble_mesh", 2, 32, 8)),
    },
    rounding = theme.rounding,
    rounding_power = theme.rounding_power,
    dim_inactive = false,
    dim_strength = 0.08,

    shadow = {
      enabled = _shadow_settings.enabled,
      range = _shadow_settings.range,
      render_power = _shadow_settings.render_power,
      sharp = _shadow_settings.sharp,
      color = _shadow_settings.color,
      color_inactive = theme.shadow_color_inactive,
      offset = { _shadow_settings.offset_x, _shadow_settings.offset_y },
      scale = _shadow_settings.scale,
    },

    blur = {
      enabled = _blur_enabled,
      size = _blur_settings.size,
      passes = _blur_settings.passes,
      new_optimizations = true,
      xray = false,
      noise = _blur_settings.noise,
      contrast = _blur_settings.contrast,
      brightness = _blur_settings.brightness,
      vibrancy = _blur_settings.vibrancy,
      vibrancy_darkness = _blur_settings.vibrancy_darkness,
      ignore_opacity = false,
      popups = false,
    },
  },

  animations = {
    enabled = _animations_enabled,
  },

  dwindle = {
    preserve_split = true,
  },

  master = {
    new_status = "master",
  },

  misc = {
    force_default_wallpaper = 0,
    disable_hyprland_logo = true,
    disable_splash_rendering = true,
    -- The splash background of the active theme (#101218 when unknown), so the
    -- frames before the session overlay match the login spinner surfaces.
    background_color = _splash_background,
    font_family = _argvus_font_family,
    splash_font_family = _argvus_font_family,
  },

  debug = {
    disable_logs = not _debug_session,
    enable_stdout_logs = _debug_session,
    colored_stdout_logs = false,
  },

  cursor = {
    no_hardware_cursors = 2,
    use_cpu_buffer = 2,
  },

  render = {
    new_render_scheduling = true,
  },

  -- XWayland enabled/disabled
  xwayland = { enabled = true },

  input = {
    kb_layout = _argvus_input.kb_layout,
    kb_variant = _argvus_input.kb_variant,
    kb_options = _argvus_input.kb_options,
    numlock_by_default = true,
    follow_mouse = 1,
    -- Mouse acceleration (disable)
    sensitivity = _argvus_input_settings.sensitivity or 0,
    accel_profile = _argvus_input_settings.accel_profile or "flat",
    natural_scroll = _argvus_input_settings.natural_scroll or false,
    scroll_factor = _argvus_input_settings.scroll_factor or 1,
    left_handed = _argvus_input_settings.left_handed or false,
    --
    touchpad = {
      natural_scroll = _input_bool(_argvus_touchpad_settings, "natural_scroll", false),
      tap_to_click = _input_bool(_argvus_touchpad_settings, "tap_to_click", true),
      tap_and_drag = _input_bool(_argvus_touchpad_settings, "tap_and_drag", true),
      clickfinger_behavior = _input_bool(_argvus_touchpad_settings, "clickfinger_behavior", false),
      disable_while_typing = _input_bool(_argvus_touchpad_settings, "disable_while_typing", true),
      middle_button_emulation = true,
      drag_lock = true,
    },
  },
})

-- Gestures ----------------------------------------------------------------------------------------
hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })

-- XWayland ----------------------------------------------------------------------------------------
-- -- Prevent invisible XWayland ghost windows from stealing focus
-- -- Use with: xwayland = { enabled = true }
hl.window_rule({
  match = { class = "^$", title = "^$", xwayland = true, float = true, fullscreen = false, pin = false },
  no_focus = true,
})

-- Animations --------------------------------------------------------------------------------------
-- Each leaf reads its speed, curve and style from effects.animation_* in config.json, written by
-- `argvus effects-toggle animations-settings`. The values come from hypr/state.lua, projected by
-- argvus-config. A missing or invalid value falls back to the default written by argvus-config.
-- A leaf without an enabled switch follows the global animations state.
-- Values are returned as text, as the callers compare and convert them.
local function _effect_value(key)
  local raw = _effect_state(key)
  if raw == nil then
    return nil
  end
  return tostring(raw)
end
local function _animation_number(key, minimum, maximum, fallback)
  local value = tonumber(_effect_value("animation_" .. key))
  if not value then
    return fallback
  end
  return math.min(math.max(value, minimum), maximum)
end
local function _animation_flag(key, fallback)
  local value = _effect_value("animation_" .. key)
  if value == "true" then
    return true
  end
  if value == "false" then
    return false
  end
  return fallback
end
local function _animation_choice(key, choices, fallback)
  local value = _effect_value("animation_" .. key)
  if value and choices[value] then
    return value
  end
  return fallback
end

-- Styles that render per leaf family in Hyprland 0.56.2. The compositor also accepts the slide
-- variants on the window and layer leaves, but draws them as pop-in or plain slide, so they are not
-- offered. `popin` is refused by the workspace leaves and `fade` by the window leaves, so a choice
-- outside its leaf's set falls back to the leaf default.
local _window_styles = {
  slide = true,
  popin = true,
  gnomed = true,
}
local _layer_styles = {
  slide = true,
  popin = true,
  fade = true,
}
local _workspace_styles = {
  slide = true,
  fade = true,
  slidefade = true,
  slidevert = true,
  slidefadevert = true,
}
local _animation_curves = { default = true, bezier = true, spring = true, linear = true, ease_out = true }
local _animation_bezier_names = {
  bezier = "argvus_bezier",
  linear = "argvus_linear",
  ease_out = "argvus_ease_out",
}

hl.curve("argvus_default", { type = "bezier", points = { { 0.05, 0.9 }, { 0.1, 1.05 } } })
-- Y points are limited to -1..2: Hyprland refuses any bezier coordinate outside that range.
hl.curve("argvus_bezier", {
  type = "bezier",
  points = {
    { _animation_number("bezier_x1", 0, 1, 0.23), _animation_number("bezier_y1", -1, 2, 1) },
    { _animation_number("bezier_x2", 0, 1, 0.32), _animation_number("bezier_y2", -1, 2, 1) },
  },
})
hl.curve("argvus_spring", {
  type = "spring",
  mass = _animation_number("spring_mass", 0.5, 10, 1),
  stiffness = _animation_number("spring_stiffness", 0.5, 2000, 238.1191),
  dampening = _animation_number("spring_dampening", 0.5, 200, 24.21279333),
})
hl.curve("argvus_linear", { type = "bezier", points = { { 0, 0 }, { 1, 1 } } })
hl.curve("argvus_ease_out", { type = "bezier", points = { { 0, 0 }, { 0.58, 1 } } })

-- Stock curves of Hyprland 0.56.2. A leaf set to "default" uses the one it ships with.
hl.curve("easeOutQuint", { type = "bezier", points = { { 0.23, 1 }, { 0.32, 1 } } })
hl.curve("almostLinear", { type = "bezier", points = { { 0.5, 0.5 }, { 0.75, 1 } } })
hl.curve("quick", { type = "bezier", points = { { 0.15, 0 }, { 0.1, 1 } } })
hl.curve("linear", { type = "bezier", points = { { 0, 0 }, { 1, 1 } } })
hl.curve("easy", { type = "spring", mass = 1, stiffness = 238.1191, dampening = 24.21279333 })

-- Leaf key (config effects.animation_<key>_*), Hyprland leaf, and the defaults used when the
-- config has no usable value. The defaults are the Hyprland 0.56.2 stock values; `stock` is the
-- curve the stock config gives the leaf. Leaves the stock config does not define keep ARGVUS
-- values and the `argvus_default` curve. `styles`, `style` and `popin` are only set for leaves
-- whose page has a Style row; `enabled` only for leaves with an Enabled switch.
local _animation_leaves = {
  {
    key = "opening",
    leaf = "windowsIn",
    styles = _window_styles,
    style = "popin",
    popin = 87,
    speed = 4.1,
    stock = "easy",
  },
  {
    key = "closing",
    leaf = "windowsOut",
    styles = _window_styles,
    style = "popin",
    popin = 87,
    speed = 1.49,
    stock = "linear",
  },
  { key = "moving", leaf = "windowsMove", enabled = true, speed = 4.79, stock = "easy" },
  {
    key = "workspace_in",
    leaf = "workspacesIn",
    styles = _workspace_styles,
    style = "slide",
    speed = 1.21,
    stock = "almostLinear",
  },
  {
    key = "workspace_out",
    leaf = "workspacesOut",
    styles = _workspace_styles,
    style = "slide",
    speed = 1.94,
    stock = "almostLinear",
  },
  { key = "special_workspace", leaf = "specialWorkspace", styles = _workspace_styles, style = "slide", speed = 5 },
  {
    key = "layers_in",
    leaf = "layersIn",
    styles = _layer_styles,
    style = "slide",
    speed = 4,
    stock = "easeOutQuint",
  },
  {
    key = "layers_out",
    leaf = "layersOut",
    styles = _layer_styles,
    style = "slide",
    speed = 1.5,
    stock = "linear",
  },
  {
    key = "fade",
    leaf = "fade",
    enabled = true,
    speed = 3.03,
    stock = "quick",
  },
  {
    key = "fade_in",
    leaf = "fadeIn",
    enabled = true,
    speed = 1.73,
    stock = "almostLinear",
  },
  {
    key = "fade_out",
    leaf = "fadeOut",
    enabled = true,
    speed = 1.46,
    stock = "almostLinear",
  },
  {
    key = "border",
    leaf = "border",
    enabled = true,
    speed = 5.39,
    stock = "easeOutQuint",
  },
  { key = "border_angle", leaf = "borderangle", enabled = true, speed = 5 },
  {
    key = "zoom",
    leaf = "zoomFactor",
    enabled = true,
    speed = 7,
    stock = "quick",
  },
  { key = "monitor_added", leaf = "monitorAdded", enabled = true, speed = 5 },
}

for _, entry in ipairs(_animation_leaves) do
  local animation = {
    leaf = entry.leaf,
    enabled = _animations_enabled,
    speed = _animation_number(entry.key .. "_speed", 1, 10, entry.speed),
  }
  if entry.enabled then
    animation.enabled = _animations_enabled and _animation_flag(entry.key .. "_enabled", entry.enabled)
  end
  if entry.styles then
    local style = _animation_choice(entry.key .. "_style", entry.styles, entry.style)
    if style == "popin" and entry.popin then
      animation.style = "popin " .. math.floor(_animation_number(entry.key .. "_popin", 1, 100, entry.popin)) .. "%"
    else
      animation.style = style
    end
  end
  local curve = _animation_choice(entry.key .. "_curve", _animation_curves, "default")
  if curve == "spring" then
    animation.spring = "argvus_spring"
  elseif curve == "default" then
    if entry.stock == "easy" then
      animation.spring = "easy"
    else
      animation.bezier = entry.stock or "argvus_default"
    end
  else
    animation.bezier = _animation_bezier_names[curve]
  end
  hl.animation(animation)
end

hl.animation({ leaf = "global", enabled = _animations_enabled, speed = 10, bezier = "default" })

-- Blur --------------------------------------------------------------------------------------------
-- Hyprland runs a single global blur pass. Layer rules only opt individual layer
-- surfaces in; translucent toplevels such as argvus-terminal take part as soon
-- as the global pass is on, because their background alpha is the surface.
-- Hyprland 0.56 has no positive per-window blur effect, so the terminal is never
-- listed here: adding a window rule could only ever subtract from the global
-- pass. Its blurred backdrop comes from the background alpha that
-- argvus-terminal derives from /effects/transparency_terminal_*.
--
-- The per-surface switches below come from the theme effects state written by
-- the Control Center, so the compositor and the UI never disagree about which
-- ARGVUS surfaces are blurred. A surface without a switch follows the global
-- blur state.
local _blur_layer_surfaces = {
  { namespace = "argvus-lifecycle" },
  { namespace = "argvus-taskbar-visual", surface = "taskbar" },
  { namespace = "argvus-dock", surface = "taskbar" },
  -- SidebarWindow pins argvus-control-panel. Older builds fall back to the
  -- Quickshell default namespace, so keep matching that too.
  { namespace = "argvus-control-panel|quickshell", surface = "control-panel" },
  { namespace = "argvus-widget-telemetry", surface = "widget-telemetry" },
  { namespace = "argvus-launcher", surface = "launcher" },
  -- The Launcher TUI: a Kitty panel on the overlay layer, blurred like the GTK one.
  { namespace = "argvus-launcher-tui", surface = "launcher" },
  -- Dunst names its layer surface "notifications". All cards share that surface:
  -- ignore_alpha keeps the rounded corners and the gaps between cards unblurred.
  { namespace = "notifications", ignore_alpha = 0.2 },
}

-- The loading splash must appear and leave in a single frame. A layer fade
-- would show the compositor background around a half-visible spinner at login.
hl.layer_rule({ match = { namespace = "argvus-loading-theme" }, no_anim = true })

-- The capture surfaces cover the screen, so they appear and leave in one frame. With
-- a layer slide or fade still running, a capture or a recording would include them.
hl.layer_rule({ match = { namespace = "^argvus-capture(-countdown|-frame)?$" }, no_anim = true })

if _blur_enabled then
  if _effect_state("blur_control-center_enabled") ~= false then
    hl.layer_rule({ match = { namespace = "argvus-keybindings" }, blur = true })
    hl.layer_rule({ match = { namespace = "argvus-emoji" }, blur = true })
    hl.layer_rule({ match = { namespace = "argvus-web-apps" }, blur = true, ignore_alpha = 0.01 })
    hl.layer_rule({ match = { namespace = "argvus-clipboard" }, blur = true, ignore_alpha = 0.01 })
    hl.layer_rule({ match = { namespace = "argvus-ocr" }, blur = true, ignore_alpha = 0.01 })
    hl.layer_rule({ match = { namespace = "argvus-capture-history" }, blur = true, ignore_alpha = 0.01 })
    hl.layer_rule({ match = { namespace = "argvus-dictation" }, blur = true, ignore_alpha = 0.01 })
    hl.layer_rule({ match = { namespace = "argvus-password-generator" }, blur = true, ignore_alpha = 0.01 })
    hl.layer_rule({ match = { namespace = "argvus-lock-timeout" }, blur = true, ignore_alpha = 0.01 })
    hl.layer_rule({ match = { namespace = "argvus-weather" }, blur = true, ignore_alpha = 0.01 })
    hl.layer_rule({ match = { namespace = "argvus-ai-agents" }, blur = true })
  end
  for _, layer in ipairs(_blur_layer_surfaces) do
    local surface = layer.surface
    if surface == nil or _theme_effect_enabled(surface .. ".blur", _blur_default) then
      if surface == "taskbar" then
        hl.layer_rule({ match = { namespace = layer.namespace }, blur = true, ignore_alpha = 0.01 })
      else
        hl.layer_rule({ match = { namespace = layer.namespace }, blur = true, ignore_alpha = layer.ignore_alpha })
      end
    end
  end
end

-- GTK animates Lifecycle. Suppress compositor snapshots on unmap so a
-- lock or suspend cannot leave a fading image behind the lock screen.
hl.layer_rule({ match = { namespace = "argvus-lifecycle(-shield)?" }, no_anim = true })

-- The color picker is a layer surface; keep it immediate even when window animations are enabled.
hl.layer_rule({ match = { namespace = "hyprpicker" }, no_anim = true })

-- Fade the selectors while keeping the color picker immediate.
hl.layer_rule({ match = { namespace = "argvus-theme-selector" }, animation = "fade" })
hl.layer_rule({ match = { namespace = "argvus-wallpapers" }, animation = "fade" })
hl.layer_rule({ match = { namespace = "argvus-layout-mode-selector" }, animation = "fade" })
hl.layer_rule({ match = { namespace = "argvus-keybindings" }, animation = "fade" })
hl.layer_rule({ match = { namespace = "argvus-emoji" }, animation = "fade" })
hl.layer_rule({ match = { namespace = "argvus-web-apps" }, animation = "fade" })
hl.layer_rule({ match = { namespace = "argvus-clipboard" }, animation = "fade" })
hl.layer_rule({ match = { namespace = "argvus-ocr" }, animation = "fade" })
hl.layer_rule({ match = { namespace = "argvus-dictation" }, animation = "fade" })
hl.layer_rule({ match = { namespace = "argvus-password-generator" }, animation = "fade" })
hl.layer_rule({ match = { namespace = "argvus-lock-timeout" }, animation = "fade" })
hl.layer_rule({ match = { namespace = "argvus-weather" }, animation = "fade" })
hl.layer_rule({ match = { namespace = "argvus-ai-agents" }, animation = "fade" })

-- Notification cards enter from the screen edge they are anchored to.
hl.layer_rule({ match = { namespace = "notifications" }, animation = "slide right" })

-- The Shell fades the taskbar itself when SUPER + Backspace toggles it, so the
-- compositor must map and unmap the surface without a layer animation.
hl.layer_rule({ match = { namespace = "^argvus-taskbar(-visual)?$" }, no_anim = true })

-- Window Rules  -----------------------------------------------------------------------------------
-- Transparency is a client-side contract: any surface that wants the wallpaper
-- visible behind it renders its own background with alpha from the
-- /effects/transparency_* pointers. The compositor only contributes blur, so no
-- rule below sets opacity. Layer surfaces are handled by their own CSS.

hl.window_rule({
  match = { class = "org.gnome.Nautilus" },
  float = false,
  size = "1399 920",
  center = true,
})
hl.window_rule({
  match = { class = "hyprfm" },
  float = false,
  size = "1399 920",
  center = true,
})
-- Workspace placement for browsers and IDEs (argvus-config: hyprland.window_rules)
for _, rule in ipairs(_load_generated_table("hypr/window-rules.lua") or {}) do
  for _, class in ipairs(rule.classes) do
    hl.window_rule({ match = { class = class }, workspace = tostring(rule.workspace) })
  end
end

hl.window_rule({ match = { class = ".*pavucontrol.*" }, float = true })
hl.window_rule({ match = { class = "org.gnome.FileRoller" }, float = true })
hl.window_rule({ match = { class = "org.gnome.Calculator" }, float = true })
-- ARGVUS applications may raise their existing window on activation.
hl.window_rule({
  name = "argvus-application-activation",
  match = { class = "^((org|sh|com)\\.argvus\\..*|argvus[-.].*)$" },
  focus_on_activate = true,
})
-- Keep the calculator compact even when the desktop uses tiled placement.
hl.window_rule({
  match = { class = "^org\\.argvus\\.Calculator$" },
  float = true,
  size = "370 420",
  center = true,
})
-- ARGVUS TODO, ARGVUS Connect, ARGVUS Backup, ARGVUS Wellness, ARGVUS Viewer and
-- ARGVUS Files open as a window the size of the Control Center, both the GTK window
-- and the terminal interface (`argvus tui-terminal --class argvus-<app>-tui`).
hl.window_rule({
  name = "argvus-application-windows",
  match = {
    class = "^(org\\.argvus\\.(Todo|Connect|Backup|Wellness|Viewer|Files)|argvus-(todo|connect|backup|wellness)-tui)$",
  },
  float = true,
  maximize = false,
  size = "1380 840",
  center = true,
})
-- ARGVUS Firewall opens the same way in both interfaces, but larger: the size
-- matches WINDOW_SIZE of its GTK window.
hl.window_rule({
  name = "argvus-firewall-window",
  match = { class = "^(org\\.argvus\\.Firewall|argvus-firewall-tui)$" },
  float = true,
  maximize = false,
  size = "1399 920",
  center = true,
})
hl.window_rule({ match = { class = "nm-connection-editor" }, float = true })
hl.window_rule({
  match = { class = "kitty", title = ".*nmtui.*" },
  float = true,
  size = "900 900",
  center = true,
})
hl.window_rule({ match = { class = "blueman-manager" }, float = true })
hl.window_rule({ match = { class = "nwg-displays" }, float = true, size = "1100 768", center = true })
-- Keep dialogs opened by the full-screen Control Panel modal above its layer surface.
hl.window_rule({ match = { class = "xdg-desktop-portal-gtk" }, float = true, center = true, pin = true })
hl.window_rule({ match = { class = "kdialog|org.kde.kdialog" }, float = true, center = true, pin = true })
hl.window_rule({
  match = {
    class = "argvus-system-monitor|argvus-cpu|argvus-mem|argvus-taskbar-cpu|argvus-taskbar-mem|cpu-temp-popup|gpu-temp-popup|argvus-du",
  },
  float = true,
  size = "1399 920",
  center = true,
})
hl.window_rule({
  match = { class = "firefox", title = ".*Picture-in-Picture.*" },
  float = true,
  pin = true,
  size = "420 320",
  center = true,
  keep_aspect_ratio = true,
})
hl.window_rule({ match = { class = "mpv" }, float = true })

-- ARGVUS Control Center: open as a floating, centered terminal window -------------------------------
hl.window_rule({
  match = { class = "argvus-control-center" },
  float = true,
  maximize = false,
  center = true,
  size = "1380 840",
})
hl.window_rule({
  match = { class = "kitty", title = ".*argvus-control-center$" },
  float = true,
  maximize = false,
  center = true,
  size = "1380 840",
})
hl.window_rule({
  name = "argvus-speech-recognition",
  match = { class = "^sh\\.argvus\\.SpeechRecognition$" },
  float = true,
  center = true,
})
-- Dedicated TUI application windows use the same compositor frame as the monitors.
hl.window_rule({
  name = "argvus-tui-applications",
  match = {
    class = "^argvus-(clipboard|ai-agents|calculator|capture|removable-devices|snippets|web-apps|weather|speech-recognition|ocr|projects|ssh)-tui$",
  },
  float = true,
  maximize = false,
  center = true,
  size = "1060 700",
})
-- A pinned capture floats over the windows and stays on every workspace.
hl.window_rule({
  name = "argvus-capture-pin",
  match = { class = "^argvus-capture-pin$" },
  float = true,
  pin = true,
})
-- The wallpaper gallery needs room for three columns of thumbnails.
hl.window_rule({
  name = "argvus-wallpapers-tui-window",
  match = { class = "^argvus-wallpapers-tui$" },
  float = true,
  maximize = false,
  center = true,
  size = "1380 840",
})
-- Kitty chooses the Emoji window size from its initial grid (100 by 25 cells).
hl.window_rule({
  name = "argvus-emoji-tui-window",
  match = { class = "^argvus-emoji-picker-tui$" },
  float = true,
  maximize = false,
  center = true,
})
hl.window_rule({
  match = { class = "argvus-password-generator" },
  float = true,
  center = true,
  size = "720 480",
})
hl.window_rule({
  match = { class = "argvus-game-snake" },
  float = true,
  maximize = false,
  center = true,
  size = "1380 840",
})
hl.window_rule({
  match = { class = "kitty", title = ".*argvus-game-snake$" },
  float = true,
  maximize = false,
  center = true,
  size = "1380 840",
})

-- Agente de autenticação do PolicyKit (pkexec) ------------------------------------------------------
-- Sem esta regra, a janela do hyprpolkitagent entra no layout em tile atrás/abaixo
-- da argvus-control-panel (que roda em layer-shell "aboveWindows"). O diálogo acaba invisível
-- ou sem foco de teclado, então o usuário nunca consegue digitar a senha e o pkexec
-- expira/falha (ex.: "argvus-accounts name" chamado pelo UserCard). Forçar float + center
-- + pin garante que o prompt sempre apareça no centro da tela, em foco, em qualquer workspace.
hl.window_rule({
  match = { class = "hyprpolkitagent" },
  float = true,
  center = true,
  pin = true,
  size = "420 260",
})

-- ================ Keybindings ================

-- Keyboard shortcuts reference
_argvus_bind("system.keybindings", mod .. " + SHIFT + question", hl.dsp.exec_cmd("argvus keybindings"))

-- About ARGVUS ------------------------------------------------------------------------------------
_argvus_bind("system.about", mod .. " + F1", hl.dsp.exec_cmd("argvus --about"))

-- Open Terminal -----------------------------------------------------------------------------------
_argvus_bind("app.terminal", mod .. " + Return", hl.dsp.exec_cmd(terminal))

-- Terminal scratchpad (dropdown on a special workspace) -------------------------------------------
_argvus_bind("app.scratchpad", mod .. " + bracketleft", hl.dsp.exec_cmd("argvus scratchpad"))

-- File Manager ------------------------------------------------------------------------------------
_argvus_bind("app.file_manager", mod .. " + Space", hl.dsp.exec_cmd(file_manager))

-- System Monitor ----------------------------------------------------------------------------------
_argvus_bind(
  "app.system_monitor",
  mod .. " + CTRL + Space",
  hl.dsp.exec_cmd(
    "argvus tui-terminal --class argvus-system-monitor --profile taskbar-monitor -- argvus system-monitor --panel"
  )
)

-- Removable storage -------------------------------------------------------------------------------
_argvus_bind("app.removable_devices", mod .. " + SHIFT + D", hl.dsp.exec_cmd("argvus --removable-devices"))
_argvus_bind("app.focus", mod .. " + SHIFT + F", hl.dsp.exec_cmd("argvus focus"))
_argvus_bind("app.clock", mod .. " + SHIFT + C", hl.dsp.exec_cmd("argvus clock"))

-- Sidebar Settings --------------------------------------------------------------------------------
_argvus_bind("widget.sidebar", mod .. " + comma", hl.dsp.exec_cmd("argvus toggle-sidebar"))
_argvus_bind("widget.sidebar_mouse", "mouse:274", hl.dsp.exec_cmd("argvus toggle-sidebar"), { mouse = true })

-- Toggle Taskbar top -------------------------------------------------------------------------------
_argvus_bind(
  "widget.taskbar_toggle",
  mod .. " + BackSpace",
  hl.dsp.exec_cmd("argvus sessionctl bars-ipc taskbar toggle")
)

-- Wallpaper settings ------------------------------------------------------------------------------
_argvus_bind("appearance.wallpaper", mod .. " + Y", hl.dsp.exec_cmd("argvus wallpapers"))

-- Theme switcher ----------------------------------------------------------------------------------
_argvus_bind("appearance.theme", mod .. " + SHIFT + T", hl.dsp.exec_cmd("argvus theme-switch"))
_argvus_bind("appearance.accent", mod .. " + SHIFT + A", hl.dsp.exec_cmd("argvus config accent"))

-- Sticky/Spaced layout mode (independent of theme) --------------------------------------------------
-- Named "layout_mode" rather than "mode" to avoid colliding with the
-- pre-existing "appearance.mode" id, which toggles GTK light/dark.
_argvus_bind("appearance.layout_mode", mod .. " + SHIFT + M", hl.dsp.exec_cmd("argvus layout-mode-menu"))

-- Inactivity lock timeout -------------------------------------------------------------------------
_argvus_bind("session.idle_timeout", mod .. " + SHIFT + L", hl.dsp.exec_cmd("argvus idle-timeout"))
_argvus_bind("session.keep_awake", mod .. " + ALT + W", hl.dsp.exec_cmd("argvus keep-awake toggle"))

-- Brightness --------------------------------------------------------------------------------------
_argvus_bind("appearance.brightness", mod .. " + SHIFT + B", hl.dsp.exec_cmd("argvus brightness-switch"))

-- Weather location --------------------------------------------------------------------------------
_argvus_bind("widget.weather", mod .. " + SHIFT + W", hl.dsp.exec_cmd("argvus weather"))

-- ARGVUS Dark/Light theme toggle ------------------------------------------------------------------
_argvus_bind("appearance.mode", mod .. " + F5", hl.dsp.exec_cmd("argvus toggle-mode"))

-- Visual effects ----------------------------------------------------------------------------------
_argvus_bind("appearance.animations", mod .. " + F6", hl.dsp.exec_cmd("argvus effects-toggle toggle"))

-- Finder ------------------------------------------------------------------------------------------
local _launcher_bin = _get_default("launcher")
local _launcher_cmd
if _launcher_bin == "argvus" or _launcher_bin == "rofi" or _launcher_bin == "" then
  _launcher_cmd = "argvus launcher"
else
  _launcher_cmd = _launcher_bin .. " --show drun"
end
_argvus_bind("app.launcher", mod .. " + D", hl.dsp.exec_cmd(_launcher_cmd))
_argvus_bind("app.projects", mod .. " + O", hl.dsp.exec_cmd("argvus projects"))
-- SUPER + CTRL + N opens the Nth project listed by argvus projects, without the menu.
for slot = 1, 9 do
  _argvus_bind("project.slot_" .. slot, mod .. " + CTRL + " .. slot, hl.dsp.exec_cmd("argvus projects open " .. slot))
end
_argvus_bind("app.ssh", mod .. " + ALT + S", hl.dsp.exec_cmd("argvus ssh"))
_argvus_bind("app.snippets", mod .. " + ALT + N", hl.dsp.exec_cmd("argvus snippets"))
_argvus_bind("app.git", mod .. " + ALT + G", hl.dsp.exec_cmd("argvus git"))

-- ARGVUS Control Center ----------------------------------------------------------------------------
_argvus_bind("system.control_center", mod .. " + ALT + C", hl.dsp.exec_cmd("argvus --control-center"))

-- Maximize Window ---------------------------------------------------------------------------------
_argvus_bind("window.maximize", mod .. " + S", hl.dsp.window.fullscreen({ mode = "maximized", action = "toggle" }))

-- Closed Window -----------------------------------------------------------------------------------
_argvus_bind("window.close", mod .. " + Q", hl.dsp.window.close())

-- Toggle the shared global Tile/Floating preference (not one window).
_argvus_bind("window.toggle_mode", mod .. " + ALT + space", hl.dsp.exec_cmd("argvus config window-mode toggle"))

-- Enable/Disable Floating Window ------------------------------------------------------------------
_argvus_bind("window.toggle_floating", mod .. " + SHIFT + space", function()
  if argvus_window_mode and argvus_window_mode.is_floating() then
    return
  end
  local win = hl.get_active_window()
  if not win then
    return
  end
  hl.dispatch(hl.dsp.window.float({ action = "toggle", window = win }))
  hl.exec_scheduled_prop_refresh_immediately()

  local monitor = win.monitor
  if win.floating and monitor then
    local size, reserved = monitor.mode, monitor.reserved
    hl.dispatch(hl.dsp.window.resize({
      x = math.max(1, math.min(1399, math.floor(size.width - reserved.left - reserved.right))),
      y = math.max(1, math.min(920, math.floor(size.height - reserved.top - reserved.bottom))),
      window = win,
    }))
    hl.dispatch(hl.dsp.window.center({ window = win }))
  end
end)

-- Window fullscreen -------------------------------------------------------------------------------
_argvus_bind("window.fullscreen", mod .. " + F", hl.dsp.window.fullscreen())

-- Split vertical/horizontal -----------------------------------------------------------------------
_argvus_bind("window.toggle_split", mod .. " + E", hl.dsp.layout("togglesplit"))

-- Tabbed windows ----------------------------------------------------------------------------------
-- Groups all windows in the current workspace into tabs.
_argvus_bind("window.group_tabs", mod .. " + W", function()
  local active = hl.get_active_window()
  if not active then
    return
  end

  local ws = active.workspace.id

  hl.dispatch(hl.dsp.group.toggle())

  for _, w in ipairs(hl.get_windows()) do
    if w.workspace.id == ws and w.address ~= active.address then
      hl.dispatch(hl.dsp.focus({
        window = "address:" .. w.address,
      }))

      for _, dir in ipairs({ "l", "r", "u", "d" }) do
        pcall(function()
          hl.dispatch(hl.dsp.window.move({
            into_group = dir,
          }))
        end)
      end
    end
  end

  hl.dispatch(hl.dsp.focus({
    window = "address:" .. active.address,
  }))
end)

-- Keep the binding ID stable for existing shortcut overrides.
_argvus_bind("window.next_tab", mod .. " + Tab", function()
  if argvus_window_mode then
    argvus_window_mode.cycle_window()
  end
end)

-- Navigate between windows ------------------------------------------------------------------------
_argvus_bind("focus.left", mod .. " + left", hl.dsp.focus({ direction = "left" }))
_argvus_bind("focus.right", mod .. " + right", hl.dsp.focus({ direction = "right" }))
_argvus_bind("focus.up", mod .. " + up", hl.dsp.focus({ direction = "up" }))
_argvus_bind("focus.down", mod .. " + down", hl.dsp.focus({ direction = "down" }))

-- Cycle focus between all windows in current workspace (including floating) -----------------------
_argvus_bind("focus.cycle_right", mod .. " + CTRL + right", function()
  local wins = hl.get_windows()
  local active = hl.get_active_window()
  if not active then
    return
  end

  -- Filter only current workspace
  local ws_wins = {}
  for _, w in ipairs(wins) do
    if w.workspace.id == active.workspace.id then
      table.insert(ws_wins, w)
    end
  end

  for i, w in ipairs(ws_wins) do
    if w.address == active.address then
      local next = ws_wins[i + 1] or ws_wins[1]
      hl.dispatch(hl.dsp.focus({ window = "address:" .. next.address }))
      break
    end
  end
end)

_argvus_bind("focus.cycle_left", mod .. " + CTRL + left", function()
  local wins = hl.get_windows()
  local active = hl.get_active_window()
  if not active then
    return
  end

  local ws_wins = {}
  for _, w in ipairs(wins) do
    if w.workspace.id == active.workspace.id then
      table.insert(ws_wins, w)
    end
  end

  for i, w in ipairs(ws_wins) do
    if w.address == active.address then
      local prev = ws_wins[i - 1] or ws_wins[#ws_wins]
      hl.dispatch(hl.dsp.focus({ window = "address:" .. prev.address }))
      break
    end
  end
end)

-- Cycle workspaces in loop (like GNOME) -----------------------------------------------------------
local function cycle_workspace(offset)
  local ok, policy = pcall(dofile, _system_config .. "/hyprland/lua/workspaces.lua")
  if not ok then
    print("ARGVUS: cannot load workspace navigation: " .. tostring(policy))
    return
  end
  policy.cycle(offset, "focused")
end

local function workspace_next()
  cycle_workspace(1)
end

local function workspace_prev()
  cycle_workspace(-1)
end

_argvus_bind("workspace.cycle", "ALT + Tab", workspace_next)
_argvus_bind("workspace.next", "CTRL + ALT + right", workspace_next)
_argvus_bind("workspace.previous", "CTRL + ALT + left", workspace_prev)
_argvus_bind("workspace.next_mouse", "mouse:276", workspace_next, { mouse = true })
_argvus_bind("workspace.previous_mouse", "mouse:275", workspace_prev, { mouse = true })

-- Move window float -------------------------------------------------------------------------------
_argvus_bind("window.move_left", mod .. " + SHIFT + left", hl.dsp.window.move({ direction = "left" }))
_argvus_bind("window.move_right", mod .. " + SHIFT + right", hl.dsp.window.move({ direction = "right" }))
_argvus_bind("window.move_up", mod .. " + SHIFT + up", hl.dsp.window.move({ direction = "up" }))
_argvus_bind("window.move_down", mod .. " + SHIFT + down", hl.dsp.window.move({ direction = "down" }))

-- Workspaces 1–9 ----------------------------------------------------------------------------------
for i = 1, 9 do
  _argvus_bind("workspace.switch." .. i, mod .. " + " .. i, hl.dsp.focus({ workspace = i }))
  _argvus_bind("workspace.move." .. i, mod .. " + SHIFT + " .. i, hl.dsp.window.move({ workspace = i }))
end

-- Volume ------------------------------------------------------------------------------------------
_argvus_bind(
  "session.volume_up",
  "XF86AudioRaiseVolume",
  hl.dsp.exec_cmd("argvus config audio volume +5 --limit 150"),
  { locked = true, repeating = true }
)
-- Keep the remaining media defaults in the same override contract.
_argvus_bind(
  "session.volume_down",
  "XF86AudioLowerVolume",
  hl.dsp.exec_cmd("argvus config audio volume -5"),
  { locked = true, repeating = true }
)
_argvus_bind("session.mute", "XF86AudioMute", hl.dsp.exec_cmd("argvus config audio mute toggle"), { locked = true })

-- Brightness --------------------------------------------------------------------------------------
_argvus_bind(
  "session.brightness_up",
  "XF86MonBrightnessUp",
  hl.dsp.exec_cmd("brightnessctl set +5%"),
  { locked = true, repeating = true }
)
_argvus_bind(
  "session.brightness_down",
  "XF86MonBrightnessDown",
  hl.dsp.exec_cmd("brightnessctl set 5%-"),
  { locked = true, repeating = true }
)

-- Multimidia --------------------------------------------------------------------------------------
_argvus_bind("session.play_pause", "XF86AudioPlay", hl.dsp.exec_cmd("playerctl play-pause"))
_argvus_bind("session.next_track", "XF86AudioNext", hl.dsp.exec_cmd("playerctl next"))
_argvus_bind("session.previous_track", "XF86AudioPrev", hl.dsp.exec_cmd("playerctl previous"))
_argvus_bind("session.stop_track", "XF86AudioStop", hl.dsp.exec_cmd("playerctl stop"))

-- Turn the monitor off/on -------------------------------------------------------------------------
_argvus_bind("session.dpms", mod .. " + SHIFT + S", hl.dsp.dpms({ action = "toggle" }))

-- Default browser ---------------------------------------------------------------------------------
local _browser_bin = _get_default("browser")
local _browser_cmd
if _browser_bin == "xdg-open" or _browser_bin == "" then
  _browser_cmd = "xdg-open https://"
else
  _browser_cmd = _browser_bin .. " https://"
end
_argvus_bind("app.browser", mod .. " + B", hl.dsp.exec_cmd(_browser_cmd))

-- Screen recording --------------------------------------------------------------------------------
_argvus_bind("record.toggle", mod .. " + G", hl.dsp.exec_cmd("argvus capture video toggle"))
_argvus_bind("record.stop", mod .. " + SHIFT + G", hl.dsp.exec_cmd("argvus capture video stop"))

-- Clipboard history -------------------------------------------------------------------------------
_argvus_bind("system.clipboard", mod .. " + H", hl.dsp.exec_cmd("argvus clipboard"))
_argvus_bind("app.password_generator", mod .. " + SHIFT + P", hl.dsp.exec_cmd("argvus password-generator"))

-- Screenshot / Print ------------------------------------------------------------------------------
_argvus_bind("screenshot.region", "Print", hl.dsp.exec_cmd("argvus capture"))
_argvus_bind("screenshot.history", "SHIFT + Print", hl.dsp.exec_cmd("argvus capture history"))
local _custom_shortcuts = _load_generated_table("hypr/custom-shortcuts.lua") or {}
local function _assistive_bind(id, default_keys, command)
  local override = _keybinding_overrides[id]
  local keys = (override and override.keys) or default_keys
  for _, custom in pairs(_custom_shortcuts) do
    if custom.enabled ~= false and custom.keys == keys then
      return
    end
  end
  _argvus_bind(id, default_keys, hl.dsp.exec_cmd(command))
end

if _path_exists(_system_config .. "/assistive-tools/keybindings.json") then
  _assistive_bind("ocr.region", mod .. " + CTRL + Print", "argvus ocr")
  _assistive_bind("dictation.toggle", mod .. " + CTRL + D", "argvus dictation toggle")
  _assistive_bind("screen_reader.toggle", mod .. " + CTRL + S", "argvus screen-reader toggle")
end
_argvus_bind("screenshot.window", mod .. " + Print", hl.dsp.exec_cmd("argvus capture image window"))
_argvus_bind("screenshot.fullscreen", mod .. " + SHIFT + Print", hl.dsp.exec_cmd("argvus capture image monitor"))

-- Mode Resize Window (keyboard) -------------------------------------------------------------------
local _in_resize = false

_argvus_bind("resize.enter", mod .. " + R", function()
  local w = hl.get_active_window()
  if w == nil then
    return
  end

  -- Toggle off
  if _in_resize then
    _in_resize = false
    hl.dispatch(hl.dsp.submap("reset"))
    return
  end

  -- Only enter resize if window is floating
  if not w.floating then
    return
  end

  _in_resize = true
  hl.dispatch(hl.dsp.submap("resize"))
end)

hl.define_submap("resize", function()
  _argvus_bind("resize.right", "right", hl.dsp.window.resize({ x = 20, y = 0, relative = true }), { repeating = true })
  _argvus_bind("resize.left", "left", hl.dsp.window.resize({ x = -20, y = 0, relative = true }), { repeating = true })
  _argvus_bind("resize.down", "down", hl.dsp.window.resize({ x = 0, y = 20, relative = true }), { repeating = true })
  _argvus_bind("resize.up", "up", hl.dsp.window.resize({ x = 0, y = -20, relative = true }), { repeating = true })

  -- Move window
  _argvus_bind(
    "resize.move_right",
    "SHIFT + right",
    hl.dsp.window.move({ x = 20, y = 0, relative = true }),
    { repeating = true }
  )
  _argvus_bind(
    "resize.move_left",
    "SHIFT + left",
    hl.dsp.window.move({ x = -20, y = 0, relative = true }),
    { repeating = true }
  )
  _argvus_bind(
    "resize.move_down",
    "SHIFT + down",
    hl.dsp.window.move({ x = 0, y = 20, relative = true }),
    { repeating = true }
  )
  _argvus_bind(
    "resize.move_up",
    "SHIFT + up",
    hl.dsp.window.move({ x = 0, y = -20, relative = true }),
    { repeating = true }
  )

  -- Escape/Return: exits submap
  _argvus_bind("resize.cancel_escape", "escape", function()
    _in_resize = false
    hl.dispatch(hl.dsp.submap("reset"))
  end)
  _argvus_bind("resize.cancel_return", "Return", function()
    _in_resize = false
    hl.dispatch(hl.dsp.submap("reset"))
  end)
end)

-- Mode Resize Window (witch mouse) ----------------------------------------------------------------
_argvus_bind("window.drag_mouse", mod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true })
_argvus_bind("window.resize_mouse", mod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- Emoji picker ------------------------------------------------------------------------------------
_argvus_bind("system.emoji_picker", mod .. " + period", hl.dsp.exec_cmd("argvus emoji-picker"))

-- Color Picker ------------------------------------------------------------------------------------
_argvus_bind("system.color_picker", mod .. " + P", hl.dsp.exec_cmd("hyprpicker -a"))

-- Calculator --------------------------------------------------------------------------------------
_argvus_bind("app.calculator", mod .. " + C", hl.dsp.exec_cmd("argvus calculator"))

-- Exit Hyprland -----------------------------------------------------------------------------------
_argvus_bind("session.exit", mod .. " + escape", hl.dsp.exec_cmd("argvus-lifecycle"))

-- Lock session ------------------------------------------------------------------------------------
_argvus_bind("session.lock", mod .. " + L", hl.dsp.exec_cmd("argvus lock"))

-- Reload Hyprland ---------------------------------------------------------------------------------
_argvus_bind("session.reload", mod .. " + SHIFT + R", hl.dsp.exec_cmd("argvus sessionctl reload"))

-- Move the taskbar status bar to the top/bottom ----------------------------------------------------
-- Bind arrow keys to move the taskbar; keep a single binding per direction
_argvus_bind("widget.taskbar_top", mod .. " + ALT + up", hl.dsp.exec_cmd("argvus windows position top"))
_argvus_bind("widget.taskbar_bottom", mod .. " + ALT + down", hl.dsp.exec_cmd("argvus windows position bottom"))
_argvus_bind(
  "widget.dock_focus",
  mod .. " + ALT + D",
  hl.dsp.exec_cmd("qs -p /usr/share/argvus/shell/qml/shell.qml ipc call dock focus")
)

-- User-created global shortcuts. Generated actions are data, never evaluated Lua.
for id, binding in pairs(_custom_shortcuts) do
  if type(binding) == "table" and binding.enabled == true then
    local ok, err = pcall(function()
      local action = binding.action
      local dispatcher
      if action.type == "command" then
        dispatcher = hl.dsp.exec_cmd(action.command)
      elseif action.type == "dispatcher" then
        local factory = hl.dsp
        for segment in action.dispatcher:gmatch("[^.]+") do
          factory = factory[segment]
        end
        if type(factory) ~= "function" then
          error("unsupported dispatcher: " .. action.dispatcher)
        end
        if action.arguments ~= nil then
          dispatcher = factory(action.arguments)
        else
          dispatcher = factory()
        end
      else
        error("unsupported shortcut action")
      end
      hl.bind(binding.keys, dispatcher)
    end)
    if not ok then
      print("ARGVUS: could not register custom shortcut " .. id .. ": " .. tostring(err))
    end
  end
end

-- User overrides ----------------------------------------------------------------------------------
-- monitors.lua: generated state loaded above, then user override takes precedence.
-- The optional package owns its binding module. Missing modules are normal.
local _ai_module = _system_config .. "/ai/hyprland.lua"
if _path_exists(_ai_module) then
  local ok, err = pcall(function()
    local register = dofile(_ai_module)
    register(_argvus_bind, mod)
  end)
  if not ok then
    print("ARGVUS: ignoring invalid optional module " .. _ai_module .. ": " .. tostring(err))
  end
end

_load_user_override("monitors.lua")
_load_user_override("rules.lua")
_load_user_override("bindings.lua")
_load_user_override("user.lua")

-- Load after normal and user rules so Floating is the final window policy.
do
  local settings = _load_generated_table("hypr/window-mode.lua") or { mode = "tile" }
  local controls_ok, controls = pcall(dofile, "/usr/share/argvus/hyprland/lua/window-controls.lua")
  if not controls_ok then
    print("ARGVUS: window controls unavailable: " .. tostring(controls))
    local failure = controls
    controls = function()
      error(failure)
    end
  end
  argvus_window_controls = controls
  local ok, api = pcall(function()
    return dofile("/usr/share/argvus/hyprland/lua/window-mode.lua")(settings.mode, controls)
  end)
  if ok then
    argvus_window_mode = api
  else
    print("ARGVUS: window mode unavailable: " .. tostring(api))
  end
end

-- Autostart ---------------------------------------------------------------------------------------
hl.on("hyprland.start", function()
  hl.exec_cmd("argvus sessionctl ready")
end)
