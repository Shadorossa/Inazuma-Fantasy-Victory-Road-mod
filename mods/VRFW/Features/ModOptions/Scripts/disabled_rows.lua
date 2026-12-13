-- vrfw: order = 170
-- VRFW's scripts of Interface ModOptions: `order` keeps the framework's one dispatch order over all its script folders (the former
-- Framework/Scripts name order, docs/internal/scripts.md).
-- Disabled menu rows: the VRFW.Menu.DisabledRow declarations of the active mods, checked and grouped by menu for the
-- menu side (Features/ModOptions/Patches/all/086_disabled_rows.lua; docs/framework/disabled-rows.md).
--- Internal: The declared disabled rows of the script VM, answered by CMND_VRFW_DISABLED_ROWS.
VRFW.disabled_row_decls = VRFW.disabled_row_decls or {}

local D = VRFW.declarations

local info, warn = VRFW.logger("disabled_rows")

local TYPE = "VRFW.Menu.DisabledRow"

local BY_MENU = nil    -- { [menu script] = { { key, layer, row, reason, help_layer, material, text_nodes_focused, text_nodes_unfocused } } }

local function load()
  if BY_MENU then return BY_MENU end
  BY_MENU = {}
  local schema, why = D.schema(TYPE)
  if not schema then
    warn(tostring(why) .. ": no menu row is drawn disabled")
    return BY_MENU
  end
  local seen, count = {}, 0
  for _, d in ipairs(D.load(schema, warn)) do
    local v = d.v
    local place = v.menu .. " " .. v.layer .. " #" .. tostring(v.row)
    if seen[place] then
      warn(string.format("%s: row %s is already declared by %s: left out", d.where, place, seen[place]))
    else
      seen[place] = d.key
      if v.help_layer ~= nil and v.reason == nil then
        warn(string.format("%s: row %s has a help_layer but no reason: its help bar stays as the game writes it", d.where, place))
      end
      local rows = BY_MENU[v.menu] or {}
      rows[#rows + 1] = {
        key = d.key, layer = v.layer, row = v.row, reason = v.reason, help_layer = v.help_layer, material = v.material,
        text_nodes_focused = v.text_nodes_focused, text_nodes_unfocused = v.text_nodes_unfocused,
      }
      BY_MENU[v.menu] = rows
      count = count + 1
    end
  end
  info(string.format("%d disabled menu row(s)", count))
  return BY_MENU
end

--- CMND_VRFW_DISABLED_ROWS(menu script) -> array of the menu's declared rows ({ key, layer, row, reason, help_layer, material, text_nodes_focused, text_nodes_unfocused }).
function VRFW.disabled_row_decls.of_menu(menu)
  return type(menu) == "string" and load()[menu] or {}
end

-- the declarations are read while the script loads (the loader's thread), not in the first menu frame that asks
local ok_load, why_load = pcall(load)
if not ok_load then
  BY_MENU = nil
  warn("disabled rows not read at load (" .. tostring(why_load) .. "): read on the first ask")
end
