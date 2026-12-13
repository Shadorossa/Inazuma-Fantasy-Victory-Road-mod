-- lua_patch.scope: lazy
-- menu_engine: UNLIMITED COPIES (VRFW base feature; docs/framework/unlimited-copies.md). The rules are evaluated by the
-- framework's script (Features/CharacterBank/Scripts/unlimited_copies.lua), the one implementation the scripts call too.
if VRFW.copies == nil then
  local M = {
    SLOT = VRFW.commands.VRFW_UNLIMITED_COPIES_SLOT,         -- CMND_VRFW_UNLIMITED_COPIES_SLOT () -> 1 / -1 / -2
    HOLDS = VRFW.commands.VRFW_UNLIMITED_COPIES_HOLDS,       -- (item) -> the item has unlimited copies in this save
    OWNED = VRFW.commands.VRFW_UNLIMITED_COPIES_OWNED,       -- (key item) -> a rule naming it is owned
    CAP = VRFW.commands.VRFW_UNLIMITED_COPIES_CAP,
    ITEM_NUM = VRFW.commands.GET_ITEM_NUM,     -- CMND_GET_ITEM_NUM (item) = the stock
    ADD = VRFW.commands.ADD_ITEM_ONLY,
    DEL = VRFW.commands.DELETE_ITEM,           -- CMND_DELETE_ITEM (item, count)
    state = {},                -- item -> the script's answer (until Reset)
    slot = nil,                -- slot answer (until Reset)
  }
  --- Advanced: State of the unlimited copies extension for equipment and cards.
  VRFW.copies = M

  local function u32(v) return VRFW.ids.unsigned(v) end

  local logger
  --- Internal: Logs through the unlimited-copies logger.
  function M.log(...)
    logger = logger or VRFW.logger.new("unlimited_copies")
    logger(...)
  end

  --- Advanced: Forgets the cached answers, the slot and the hidden counters.
  function M.reset()
    M.state, M.slot, M.hidden = {}, nil, nil
    if VRFW.chronicle ~= nil then
      pcall(VRFW.chronicle.reset)
    end
  end

  --- Advanced: True when the active save slot is the one the rule covers.
  function M.slot_ok()
    if M.slot == nil then
      local st = VRFW.host.command(M.SLOT)
      if type(st) ~= "number" then
        return false                               -- no answer: asked again next time
      end
      M.slot = st
    end
    return M.slot == 1
  end

  --- Internal: True when item `item` has unlimited copies in this save (the script's rules; no answer = no, asked
  --- again next time).
  function M.unlimited(item)
    item = u32(item)
    if item == 0 then
      return false
    end
    local s = M.state[item]
    if s ~= nil then
      return s
    end
    s = VRFW.host.command(M.HOLDS, item)
    if type(s) ~= "boolean" then
      return false
    end
    M.state[item] = s
    return s
  end

  --- Advanced: True when an unlimited rule covers `key` (an item id, or its name `<Mod>.Item.<Name>`) and it is owned (the script's rules).
  function M.owned(key)
    return VRFW.host.command(M.OWNED, type(key) == "string" and key or u32(key)) == true
  end

  --- Internal: mesh ids of a list row's bag box (the focus animation shows them again). Never the number's
  --- placeholder `_num_have_dmy01`: the retail row keeps it hidden, and shown it draws a white block after the number.
  M.STOCK_MESHES = {1228576956 --[[_base_have01]], 2037408502 --[[_icon_have01]]}

  --- Advanced: Hides the bag counter of a list row (owner 2026-12-06: the «E» box with the equipped count stays).
  function M.hide_counters(layer, inst)
    funcLuaMenuCommand(2158717427, layer, 3426045766 --[[_pos_have01]], false, inst)
    for _, m in ipairs(M.STOCK_MESHES) do
      pcall(funcLuaMenuCommand, VRFW.commands.SET_MESH_VISIBLE, layer, m, false, inst)
    end
    funcLuaMenuCommand(1233047821 --[[number visible]], layer, inst, 3334923667 --[[num_have01]], false)
  end

  --- Internal: Shows the bag counter of a list row again.
  function M.show_counters(layer, inst)
    funcLuaMenuCommand(2158717427, layer, 3426045766 --[[_pos_have01]], true, inst)
    funcLuaMenuCommand(1233047821 --[[number visible]], layer, inst, 3334923667 --[[num_have01]], true)
    for _, m in ipairs(M.STOCK_MESHES) do
      pcall(funcLuaMenuCommand, VRFW.commands.SET_MESH_VISIBLE, layer, m, true, inst)
    end
  end

  --- Advanced: Sets up the bag counter of a list row for `item`; answers true when it is hidden: the item is unlimited
  --- and owned (`owned` = false keeps it, nil = owned).
  function M.list_row(layer, inst, item, owned)
    if owned == false or not M.unlimited(item) then
      if M.hidden ~= nil and M.hidden[layer .. ":" .. inst] then
        M.hidden[layer .. ":" .. inst] = nil
        M.show_counters(layer, inst)               -- a reused instance that held an unlimited row
      end
      return false
    end
    --- Internal: set of hidden layer and instance keys.
    M.hidden = M.hidden or {}
    M.hidden[layer .. ":" .. inst] = true
    M.hide_counters(layer, inst)
    return true
  end

  --- Advanced: Hooks the move list of menu `stem` (rows on layer `item_layer`, UpdateListItem(layer, instance, entry,
  --- new, owned count, equipped count, ...); the entry is the row's item id, the retail row asks ITEM_TO_SKILL with it):
  --- each row filled or reused hides its bag counter while its item is unlimited and owned (the «E» box stays), a focus
  --- change hides it again on the hidden rows (the focus animation shows the bag box), OnInit forgets the answers.
  function M.attach_list(stem, item_layer)
    local id = "VRFW.unlimited_copies_list"
    VRFW.host.on(stem, "OnInit", { id = id, phase = "after", fn = function()
      M.reset()
      M.row_logged = nil
    end })
    VRFW.host.on(stem, "UpdateListItem", { id = id, phase = "after", fn = function(_, layer, inst, item, _, have, worn)
      if layer ~= item_layer or type(inst) ~= "number" or type(item) ~= "number" then
        return
      end
      -- owned: a copy in the bag or worn (the row's two counters)
      local owned = (tonumber(have) or 0) + (tonumber(worn) or 0) > 0
      local hidden = M.list_row(layer, inst, item, owned)
      -- TEMP (owner's next log, 2026-12-06): the first row of each opening, to confirm the entry is the item id
      if not M.row_logged then
        M.row_logged = true
        M.log("list row", stem, string.format("%08X", u32(item)), "unlimited", tostring(M.unlimited(item)), "owned",
          tostring(owned), "hidden", tostring(hidden))
      end
    end })
    VRFW.host.on(stem, "OnChangeFocus", { id = id, phase = "after", fn = function()
      if M.hidden == nil then
        return
      end
      local prefix = item_layer .. ":"
      for key in pairs(M.hidden) do
        if key:sub(1, #prefix) == prefix then
          M.hide_counters(item_layer, tonumber(key:sub(#prefix + 1)))
        end
      end
    end })
  end

  local function num(item)
    local n = VRFW.host.command(M.ITEM_NUM, item)
    return tonumber(n) or 0
  end

  --- Advanced: The current stock of each item id, as a table.
  function M.snapshot(items)
    local t = {}
    for _, id in ipairs(items) do
      id = u32(id)
      if id ~= 0 and t[id] == nil and M.unlimited(id) then
        local c = num(id)
        if c >= 1 then
          t[id] = c                                -- only owned items: an item is never created or emptied
        end
      end
    end
    return t
  end

  --- Advanced: Gives back the stock added since `before` (table from snapshot).
  function M.restore(before, handleOf)
    for id, s0 in pairs(before) do
      local now = num(id)
      if now > s0 then
        local h, extra = handleOf ~= nil and handleOf(id) or nil, false
        if h == nil or h == 0 then                 -- not on this board: the stack's handle the retail way
          h = funcLuaCommand(M.ADD, id, 1, false) or 0
          extra = true
          now = num(id)
        end
        local okC, st, e0, e1 = pcall(funcLuaCommand, M.CAP, h, id, now, s0)
        if okC and st == 1 then
          funcLuaCommand(M.DEL, id, now - s0)
        elseif extra then
          funcLuaCommand(M.DEL, id, 1)             -- at least undo the own copy
        end
        local after = num(id)
        M.log("equip keeps the owned count", string.format("%08X", id), "owned", s0, "after equip", now,
          "equipped", tostring(e0), "->", tostring(e1), "status", tostring(st), "now", after,
          after == s0 and "OK" or "NOT RESTORED")
      end
    end
  end
end
