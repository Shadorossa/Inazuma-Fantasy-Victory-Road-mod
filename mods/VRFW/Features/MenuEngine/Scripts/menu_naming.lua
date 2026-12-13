-- vrfw: order = 331
-- Menu naming settings: a layer instance named again (its OnOpenLayer runs MENU_DEF.NameSettingEnd a second time) gets
-- new name and value arrays from the game's init, but the init keeps the append slot and the value base of the first
-- naming, so the names land past the new arrays and corrupt the heap (title_menu_2's information banner, 2026-12-10).
-- The post hook starts both counters at 0, as a fresh naming object has them (docs/framework/help-screen.md §4).

MenuNaming = MenuNaming or {}

local _, warn = VRFW.logger("menu_naming")

local wr = VRFW.memory.write

-- the naming object's append slot (next name entry) and value base (next value index), u16 each
local APPEND_SLOT, VALUE_BASE = 0x48, 0x4E

-- After the init made the arrays: the next name goes to slot 0 and its values from index 0.
local function init_post(ev)
  local naming = ev.args[1]
  if not naming then return nil end
  wr("u16", naming + APPEND_SLOT, 0)
  wr("u16", naming + VALUE_BASE, 0)
  return nil
end

local ok, r, e = pcall(VRFW.hook.apply, "MenuNaming.Init")
if ok and r == true then
  VRFW.on("hook:MenuNaming.Init:post", init_post)
else
  warn("detour not installed: " .. tostring(ok and e or r))
end
