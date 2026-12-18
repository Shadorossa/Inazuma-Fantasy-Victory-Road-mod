-- lua_patch.scope: lazy
-- menu_engine: VRFW.passive_rows, the passive plate rows a card shows (docs/framework/passive-config.md section 2c).
-- A row whose slot CMND_VRFW_PASSIVE_CONFIG_SLOT answers of kind none (a slot the layout of the card's place keeps
-- empty) is not shown; a plate that splits its rows into pages keeps only the pages with a shown row; a row of kind
-- archetype is an archetype passive (a plate may draw it apart); a card with no shown row (his place gives the none
-- layout: the album, the card lists) is offered no passive page at all (VRFW.player_pages removes it).
if VRFW.passive_rows == nil then
  local P = {
    -- the slot kind codes of an archetype slot and of a slot kept empty (VRFW.passive_config.rules KIND_CODE)
    KIND_ARCHETYPE = 3,
    KIND_NONE = 4,
    -- the plate's passive rows (0-4: the game's 5 passive slots, VRFW.passive_config.rules N_SLOTS)
    SLOT_ROWS = 5,
  }
  --- Advanced: The passive plate rows a card shows.
  VRFW.passive_rows = P

  --- Advanced: True when passive row `row` (0-4) of character `handle` shows: false for a slot the slot rules or his
  --- roster place keep empty. True for no handle (the game's own rows). Call: in a handler.
  function P.shown(handle, row)
    return P.kind(handle, row) ~= P.KIND_NONE
  end

  --- Advanced: The slot kind code of passive row `row` (0-4) of character `handle` (0 any for no handle or a service
  --- that is off). Call: in a handler.
  function P.kind(handle, row)
    if type(handle) ~= "number" or handle == 0 then
      return 0
    end
    local _, _, _, _, kind = VRFW.host.command(VRFW.commands.VRFW_PASSIVE_CONFIG_SLOT, handle, row)
    return type(kind) == "number" and kind or 0
  end

  --- Advanced: True when passive row `row` (0-4) of character `handle` is closed: the plate shows its lock (false for no
  --- handle). Call: in a handler.
  function P.locked(handle, row)
    if type(handle) ~= "number" or handle == 0 then
      return false
    end
    local _, _, locked = VRFW.host.command(VRFW.commands.VRFW_PASSIVE_CONFIG_SLOT, handle, row)
    return locked == true
  end

  --- Advanced: True when passive row `row` of character `handle` is an archetype slot. Call: in a handler.
  function P.archetype(handle, row)
    return P.kind(handle, row) == P.KIND_ARCHETYPE
  end

  --- Advanced: True when character `handle` shows at least one passive row, so a plate offers him its passive page
  --- (true for no handle or a service that is off: the game's own page). Call: in a handler.
  function P.offered(handle)
    for row = 0, P.SLOT_ROWS - 1 do
      if P.shown(handle, row) then
        return true
      end
    end
    return false
  end

  --- Advanced: The pages `pages` (a list of row lists, rows 0-4) of character `handle` with only his shown rows; a page
  --- left without rows is dropped, and a card with no shown row keeps one empty page. Call: in a handler.
  function P.pages(handle, pages)
    local out = {}
    for _, rows in ipairs(pages) do
      local kept = {}
      for _, row in ipairs(rows) do
        if P.shown(handle, row) then
          kept[#kept + 1] = row
        end
      end
      if #kept > 0 then
        out[#out + 1] = kept
      end
    end
    if #out == 0 then
      out[1] = {}
    end
    return out
  end
end
