-- vrfw: order = 670
-- VRFW's scripts of Interface Transitions: `order` keeps the framework's one dispatch order over all its script folders (the former
-- Framework/Scripts name order, docs/internal/scripts.md).
-- PC pacing (docs/framework/pc-pacing.md): the option row mod_options.pc_pacing picks a preset of [config.pc_pacing]
-- (each [config.pc_pacing.<preset>] names the row value that picks it: «PC», «Instant») or, for a value without one,
-- «Retail» (the game's own timings).
-- Fades: the preset's values go to the native tables VRFW.PcPacing (one entry per scoped bright-fade layer) and
-- VRFW.PcPacing.PlayModes, read by the pre answer of hook BrightFade.Layer (Features/Transitions/Code/bright_fade.toml), which also checks
-- the network session and the match at each fade. Colour: VRFW.PcPacing.FadeColour (channel -> 0..1) and
-- VRFW.PcPacing.WhitePlayModes, read by the colour answers of the same hook: a white fade of a scoped layer turns
-- black outside a match and those play modes. Menu waits: CMND_VRFW_PC_PACING answers the menus' wait wrapper
-- (Features/Transitions/Patches/all/100_pc_pacing.lua) and the save of a return to the title (110_title_save.lua). A network
-- session always keeps the game's timings.

VRFW.pc_pacing = VRFW.pc_pacing or {}

local info, warn = VRFW.logger("pc_pacing")

local OPTION = "mod_options.pc_pacing"     -- the preset row: 0 (Retail) is also its value while its group is off
local FADE_TABLE = "VRFW.PcPacing"         -- scoped layer -> { fade_scale, fade_floor_s }
local MODES_TABLE = "VRFW.PcPacing.PlayModes"  -- scoped engine play modes
local COLOUR_TABLE = "VRFW.PcPacing.FadeColour"  -- channel 0..2 -> the colour a scoped white fade takes
local WHITE_MODES_TABLE = "VRFW.PcPacing.WhitePlayModes"  -- engine play modes whose white fades stay white
local CONFIG = "pc_pacing"                 -- the framework config section of the presets
local SCOPE_KEYS = { "fade_layers", "play_modes", "white_fade_play_modes" }   -- the section's lists, shared by every preset
local COLOUR_KEY = "fade_colour"            -- the section's colour, shared by every preset
local CHANNELS = 3                          -- red, green, blue
local PRESET_KEYS = { "fade_scale", "fade_floor_s", "wait_scale", "min_display_scale", "background_title_save" }  -- what each preset sets

local config = nil        -- the checked section: { scope = {...}, by_value = { [row value] = { name, values } } }
local row_value = 0       -- the row's value in force
local published = nil     -- the preset name the fade tables hold: nil before the first publish, "game" for none

-- A number of 0 or more (not NaN).
local function amount(v)
  return type(v) == "number" and v == v and v >= 0
end

-- A list of whole numbers of 0 or more.
local function whole_list(v)
  if type(v) ~= "table" then return false end
  for _, n in ipairs(v) do
    if not amount(n) or n ~= math.floor(n) then return false end
  end
  return true
end

-- A list of CHANNELS numbers from 0 to 1.
local function colour(v)
  if type(v) ~= "table" or #v ~= CHANNELS then return false end
  for _, n in ipairs(v) do
    if not amount(n) or n > 1 then return false end
  end
  return true
end

-- The checked [config.pc_pacing] section, or nil and why.
local function read_config()
  local section = VRFW.config(CONFIG, {})
  local out = { scope = {}, by_value = {} }
  for _, key in ipairs(SCOPE_KEYS) do
    if not whole_list(section[key]) then
      return nil, string.format("[config.%s] %s = %s is not a list of whole numbers of 0 or more", CONFIG, key, tostring(section[key]))
    end
    out.scope[key] = section[key]
  end
  if not colour(section[COLOUR_KEY]) then
    return nil, string.format("[config.%s] %s = %s is not a list of %d numbers from 0 to 1", CONFIG, COLOUR_KEY, tostring(section[COLOUR_KEY]), CHANNELS)
  end
  out.colour = section[COLOUR_KEY]
  for name, preset in pairs(section) do
    if type(preset) == "table" and preset[1] == nil and next(preset) ~= nil then
      local where = string.format("[config.%s.%s]", CONFIG, name)
      if not amount(preset.value) or preset.value ~= math.floor(preset.value) then
        return nil, where .. " value is not the whole row value that picks it"
      end
      if out.by_value[preset.value] then
        return nil, string.format("%s value = %d also picks [config.%s.%s]", where, preset.value, CONFIG, out.by_value[preset.value].name)
      end
      local values = {}
      for _, key in ipairs(PRESET_KEYS) do
        if not amount(preset[key]) then
          return nil, string.format("%s %s = %s is not a number of 0 or more", where, key, tostring(preset[key]))
        end
        values[key] = preset[key]
      end
      out.by_value[preset.value] = { name = name, values = values }
    end
  end
  return out
end

-- Reads the preset row; an unreadable row counts as value 0 («Retail»).
local function read_preset()
  local ok, value = pcall(VRFW.option, OPTION)
  row_value = ok and tonumber(value) or 0
end

-- The preset in force ({ name, values }), or nil for the game's timings (a value without a preset, or a bad config).
local function preset()
  return config and config.by_value[row_value] or nil
end

-- One line with what is in force, for the log.
local function describe(p)
  if not p then return "game timings" end
  local parts = {}
  for _, key in ipairs(PRESET_KEYS) do parts[#parts + 1] = key .. " " .. tostring(p.values[key]) end
  for _, key in ipairs(SCOPE_KEYS) do parts[#parts + 1] = key .. " [" .. table.concat(config.scope[key], ", ") .. "]" end
  parts[#parts + 1] = COLOUR_KEY .. " [" .. table.concat(config.colour, ", ") .. "]"
  return p.name .. ": " .. table.concat(parts, ", ")
end

-- Writes the fade tables from the preset in force and logs each change, with its effective values, with `why`.
local function publish(why)
  local p = preset()
  local now = p and p.name or "game"
  if now == published then return end
  VRFW.native.table_clear(FADE_TABLE)
  VRFW.native.table_clear(MODES_TABLE)
  VRFW.native.table_clear(COLOUR_TABLE)
  VRFW.native.table_clear(WHITE_MODES_TABLE)
  if p then
    for _, layer in ipairs(config.scope.fade_layers) do
      VRFW.native.table_set(FADE_TABLE, layer, { fade_scale = p.values.fade_scale, fade_floor_s = p.values.fade_floor_s })
    end
    for _, mode in ipairs(config.scope.play_modes) do
      VRFW.native.table_set(MODES_TABLE, mode, 1)
    end
    for channel, value in ipairs(config.colour) do
      VRFW.native.table_set(COLOUR_TABLE, channel - 1, value)
    end
    for _, mode in ipairs(config.scope.white_fade_play_modes) do
      VRFW.native.table_set(WHITE_MODES_TABLE, mode, 1)
    end
  end
  published = now
  info(string.format("preset %s (%s; row %s)", describe(p), why, tostring(row_value)))
end

-- Looks at the preset row again and publishes what is in force.
local function refresh(why)
  read_preset()
  publish(why)
end

-- CMND_VRFW_PC_PACING() -> wait scale, minimum display scale, background title save (1 or 0); nothing (the game's
-- timings and order) for Retail or a network session.
function VRFW.pc_pacing.command()
  refresh("a menu wait asked")
  local p = preset()
  if not p then return nil end
  -- a session that is up or cannot be read keeps the game's waits
  if VRFW.network.session_up() ~= false then return nil end
  return p.values.wait_scale, p.values.min_display_scale, p.values.background_title_save > 0 and 1 or 0
end

local function start()
  local checked, why = read_config()
  if not checked then warn(why .. ": the game's timings stay") end
  config = checked
  read_preset()
  publish("start")
end

start()

-- the option registry may answer the row only once the menus run: each menu opening looks again
VRFW.on("menu:open:post", function()
  refresh("menu opened")
  return nil
end)

VRFW.on("option:changed", function(ev)
  if ev.key == OPTION then refresh("option changed") end
  return nil
end)
