-- lua_patch.scope: lazy
-- menu_engine: the move list's groups, VRFW.ability_list_groups (docs/framework/ability-list-groups.md).
if VRFW.ability_list_groups == nil then
  local K = {
    GROUPS = VRFW.commands.VRFW_ABILITY_LIST_GROUPS,         -- (groups text) -> groups kept
    ROW = VRFW.commands.VRFW_ABILITY_LIST_GROUP_ROW,         -- (item) -> group (0 = no header), open
    FOCUS = VRFW.commands.VRFW_ABILITY_LIST_GROUP_FOCUS,     -- () -> group, open, row, first row, scroll row
    TOGGLE = VRFW.commands.VRFW_ABILITY_LIST_GROUP_TOGGLE,   -- (group) -> done
    UI_FLAG = VRFW.commands.VRFW_UI_FLAG_SET,                -- (flag, value)
    FLAG = "vrfw_ability_list_groups",
    HEADER_ITEM = "VRFW.AbilityListGroup.",                  -- a header row's item id is the crc32 of this and the name
    LIST = VRFW.crc32("team05_03_ability_list"),
  }
  local Groups = { on = false }
  --- Advanced: Groups of the move list's move tabs, each under a header row that opens and closes it.
  VRFW.ability_list_groups = Groups

  --- Advanced: VRFW.ability_list_groups.set(groups): the next builds of the move list are split into `groups`, a list of
  --- {name, kinds = {aura words}, open} (no kinds = every technique no other group holds; open = how it starts, once a
  --- session); nil = no groups. Answers true when the groups are on. Call before the game's OnInit builds the list.
  function Groups.set(groups)
    local kept = 0
    if groups ~= nil then
      local parts = {}
      for i, g in ipairs(groups) do
        parts[i] = g.name .. ":" .. table.concat(g.kinds or {}, "+") .. ":" .. (g.open and "1" or "0")
      end
      local ok, n = VRFW.host.try_command(K.GROUPS, table.concat(parts, ","))
      kept = ok and tonumber(n) or 0
    end
    Groups.on = kept > 0
    VRFW.host.try_command(K.UI_FLAG, VRFW.crc32(K.FLAG), Groups.on and 1 or 0)
    return Groups.on
  end

  --- Advanced: VRFW.ability_list_groups.header_item(name): the item id of the header row of group `name`.
  function Groups.header_item(name)
    return VRFW.ids.unsigned(VRFW.crc32(K.HEADER_ITEM .. name))
  end

  --- Advanced: VRFW.ability_list_groups.is_open(item): the group of header row `item` shows open.
  function Groups.is_open(item)
    local group, open = VRFW.host.command(K.ROW, item)
    return (tonumber(group) or 0) > 0 and open == true
  end

  --- Advanced: VRFW.ability_list_groups.focused(): the group whose header row is focused (0 = the focus is on none).
  function Groups.focused()
    return Groups.on and tonumber((VRFW.host.command(K.FOCUS))) or 0
  end

  --- Advanced: VRFW.ability_list_groups.skip_header(): moves the focus from a header row to the first row that is none.
  function Groups.skip_header()
    if not Groups.on then return end
    local group, _, _, first = VRFW.host.command(K.FOCUS)
    if (tonumber(group) or 0) > 0 and (tonumber(first) or -1) >= 0 then
      VRFW.host.menu_command(VRFW.commands.LIST_FOCUS_ROW, K.LIST, first)
    end
  end

  --- Advanced: VRFW.ability_list_groups.toggle(): opens or closes the group of the focused header row; the list keeps its
  --- scroll and the header keeps the focus. Answers whether it did.
  function Groups.toggle()
    if not Groups.on then return false end
    local group, _, row, _, scroll = VRFW.host.command(K.FOCUS)
    if (tonumber(group) or 0) == 0 or VRFW.host.command(K.TOGGLE, group) ~= true then return false end
    VRFW.host.menu_command(VRFW.commands.LIST_REFRESH, K.LIST, true)
    -- the refresh scrolls to the top: the last row shown until now brings the scroll back, then the header the focus
    VRFW.host.menu_command(VRFW.commands.LIST_FOCUS_ROW, K.LIST, scroll)
    VRFW.host.menu_command(VRFW.commands.LIST_FOCUS_ROW, K.LIST, row)
    return true
  end
end
