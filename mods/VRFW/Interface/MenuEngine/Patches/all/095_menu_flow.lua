-- lua_patch.scope: lazy

-- VRFW.menu_flow: one loader.log line per menu flow event of a screen (its layer group changes, its Back, its
-- FinalizeMenu, and the menu commands named for it), behind the debug switch `menu_flow` (docs/framework/debug-flags.md).
-- Events only: nothing runs per frame. Used to see where a screen's Back goes (owner 2026-11-30: «Equipamiento» left
-- blank after Back: equip_menu_select / equip_menu_list and the lineup screen's wait for equip_menu).
--- Advanced: Namespace: event-driven trace of a screen's menu flow (debug switch menu_flow); holds trace().
VRFW.menu_flow = VRFW.menu_flow or {}

local SWITCH = "menu_flow"

-- The name of id `v` among the names `names` lists (crc32 -> name), else its hex form.
local function name_of(names, v)
  if type(v) ~= "number" then
    return tostring(v)
  end
  return names[v] or string.format("0x%08X", v)
end

-- The crc32 -> name table of a list of names.
local function names_of(list)
  local t = {}
  for _, n in ipairs(list or {}) do
    t[VRFW.name_ids[n]] = n
  end
  return t
end

--- Advanced: VRFW.menu_flow.trace(stem, spec): with the debug switch menu_flow on, logs this script's OnChangeLayerGroup, OnBack and FinalizeMenu, and each command of spec.commands ({VRFW.commands key, ...}, sent with funcLuaCommand or funcLuaMenuCommand) whose first argument is one of spec.menus (names). spec.names: names the log prints instead of ids. Answers whether the trace is on. Call from OnInit.
function VRFW.menu_flow.trace(stem, spec)
  spec = spec or {}
  local ok, on = pcall(funcLuaCommand, VRFW.commands.VRFW_DEBUG_SWITCH, SWITCH)
  if not ok or on ~= true or VRFW.host == nil then
    return false
  end
  local log = VRFW.logger.new("VRFW menu_flow " .. stem)
  local names = names_of(spec.names)
  local menus = names_of(spec.menus)
  for id, n in pairs(menus) do
    names[id] = n
  end
  local owner = "VRFW.menu_flow." .. stem
  VRFW.host.on(stem, "OnChangeLayerGroup", { id = owner, phase = "before", fn = function(group)
    log("OnChangeLayerGroup", name_of(names, group))
  end })
  VRFW.host.on(stem, "OnBack", { id = owner, phase = "after", fn = function(...)
    log("OnBack", ...)
  end })
  VRFW.host.on(stem, "FinalizeMenu", { id = owner, phase = "before", create = true, fn = function()
    log("FinalizeMenu")
  end })
  if type(spec.commands) == "table" and VRFW.host.hook_command ~= nil then
    local ids, labels = {}, {}
    for _, key in ipairs(spec.commands) do
      local c = VRFW.commands[key]
      ids[#ids + 1], labels[c] = c, key
    end
    local function handler(nxt, cmd, target, ...)
      local r = table.pack(nxt(cmd, target, ...))
      if menus[target] ~= nil then
        log(labels[cmd], name_of(names, target), "->", tostring(r[1]))
      end
      return table.unpack(r, 1, r.n)
    end
    VRFW.host.hook_command(ids, handler, owner, { menu = true })
    VRFW.host.hook_command(ids, handler, owner)
  end
  log("on")
  return true
end
