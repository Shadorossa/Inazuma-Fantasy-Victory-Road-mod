-- lua_patch.scope: lazy
-- menu_engine: the move list's locked rows, VRFW.ability_list_locked (docs/framework/ability-list-locked.md).
if VRFW.ability_list_locked == nil then
  local K = {
    CATALOG = VRFW.commands.VRFW_ABILITY_LIST_CATALOG,           -- (kinds text, items text) -> items kept
    CATALOG_SIZE = VRFW.commands.VRFW_ABILITY_LIST_CATALOG_SIZE, -- () -> items in the catalogue
    CATALOG_TEXT = VRFW.commands.VRFW_ABILITY_LIST_CATALOG_TEXT, -- () -> kinds text, items text (scripts)
    LOCKED = VRFW.commands.VRFW_ABILITY_LIST_LOCKED,             -- (item) -> bool | () -> count
    UI_FLAG = VRFW.commands.VRFW_UI_FLAG_SET,                    -- (flag, value)
    FLAG = "vrfw_ability_list_locked",
  }
  local Locked = { on = false }
  --- Advanced: Locked rows of the move list: every technique of the shown tab, the ones the bag lacks included.
  VRFW.ability_list_locked = Locked

  local function send_catalogue()
    local ok, size = VRFW.host.try_command(K.CATALOG_SIZE)
    if ok and (tonumber(size) or 0) > 0 then return end
    local okt, kinds, items = VRFW.host.try_command(K.CATALOG_TEXT)
    if not okt or type(items) ~= "string" or items == "" then return end
    VRFW.host.try_command(K.CATALOG, type(kinds) == "string" and kinds or "", items)
  end

  --- Advanced: The next builds of the move list add the locked rows (on) or not.
  function Locked.set(on)
    on = on == true
    if on then send_catalogue() end
    Locked.on = on
    VRFW.host.try_command(K.UI_FLAG, VRFW.crc32(K.FLAG), on and 1 or 0)
  end

  --- Advanced: The last build of the move list added item as a locked row.
  function Locked.is_locked(item)
    if not Locked.on or item == nil or item == 0 then return false end
    local ok, r = VRFW.host.try_command(K.LOCKED, item)
    return ok and r == true
  end

  --- Advanced: How many locked rows the last build of the move list added.
  function Locked.count()
    local ok, n = VRFW.host.try_command(K.LOCKED)
    return ok and (tonumber(n) or 0) or 0
  end
end
