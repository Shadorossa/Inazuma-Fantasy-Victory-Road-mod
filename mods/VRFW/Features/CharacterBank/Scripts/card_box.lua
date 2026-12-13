-- vrfw: order = 40
-- The hidden card box's script side (docs/framework/card-box.md): the commands the menus call. The cards themselves
-- move in the save engine's read path (Rust, vrfw_base::saves::card_box): a rule names the copies it hides here, and
-- they leave the save at the slot's next read; this file only relays and checks the arguments.
if VRFW.card_box ~= nil then
  local Box = VRFW.card_box
  local Commands = {}
  Box.commands = Commands
  local info = VRFW.logger("card box")

  -- the handles of a comma list ("h1,h2,...")
  local function handles_of(list)
    local out = {}
    for h in tostring(list or ""):gmatch("[^,]+") do
      local n = tonumber(h)
      if n ~= nil and n ~= 0 then out[#out + 1] = n end
    end
    return out
  end

  -- `CMND_VRFW_CARD_BOX_WANT(rule, "h1,h2,...")`: rule `rule` hides exactly these club players; answers how many
  -- card ids were noted, or why not.
  function Commands.want(rule, list)
    if type(rule) ~= "string" or rule == "" then return "no_rule" end
    local n, why = Box.want(rule, handles_of(list))
    if n == nil then
      info("rule " .. rule .. ": not noted (" .. tostring(why) .. ")")
      return tostring(why)
    end
    return n
  end

  -- `CMND_VRFW_CARD_BOX_LIST()`: the boxed cards of the loaded slot, oldest first (see VRFW.card_box.entries); an
  -- empty list when none or no player slot is loaded.
  function Commands.list()
    local entries = Box.entries()
    return type(entries) == "table" and entries or {}
  end

  -- `CMND_VRFW_CARD_BOX_COUNT()`: how many cards the loaded slot's box holds (0 when none or no player slot is loaded).
  function Commands.count()
    local n = Box.count()
    return type(n) == "number" and n or 0
  end

  -- The stats of a record's trained points (prm_growth) in engine order, the game's retired speed left out.
  function Commands.trained_stats()
    local index = VRFW.character.stats.INDEX
    local names = {}
    for name, i in pairs(index) do
      if i < index.speed then names[i + 1] = name end
    end
    return names
  end

  -- `CMND_VRFW_CARD_BOX_LAYOUT()`: the box screen's layout, tabs and sorts (VRFW's options.toml [config.card_box.menu])
  -- and the team menu row's place (dock_row_after); nil when the section is missing.
  function Commands.layout()
    local section = VRFW.config("card_box", {})
    local menu = type(section) == "table" and section.menu or nil
    if type(menu) ~= "table" then
      info("[config.card_box.menu] is missing: the box screen does not open")
      return nil
    end
    local layout = {}
    for key, value in pairs(menu) do layout[key] = value end
    layout.dock_row_after = section.dock_row_after
    layout.stats = Commands.trained_stats()
    return layout
  end

  -- The key every active mod's options.toml may set to have the team menu's «Banco oculto» row left out while the box
  -- is empty (VRFW's own value is false: the row shows greyed).
  local HIDE_WHEN_EMPTY = "config.card_box.hide_when_empty"

  -- `CMND_VRFW_CARD_BOX_HIDE_WHEN_EMPTY()`: true while an active mod's options.toml sets [config.card_box]
  -- hide_when_empty = true (a live-toggle mod switched off does not count); the team menu row asks it when its list is
  -- built (docs/framework/card-box.md §4).
  function Commands.hide_when_empty()
    for _, file in ipairs(VRFW.files.declarations("options.toml", HIDE_WHEN_EMPTY) or {}) do
      local section = type(file.data) == "table" and type(file.data.config) == "table" and file.data.config.card_box or nil
      local on = type(VRFW.mod_is_on_now) ~= "function" or VRFW.mod_is_on_now(file.live or file.mod)
      if on and type(section) == "table" and section.hide_when_empty == true then
        return true
      end
    end
    return false
  end

  -- `CMND_VRFW_CARD_BOX_ACTIVE()`: true while a slot the box works on is loaded (a player slot, not a reserved one).
  function Commands.active()
    return Box.active() == true
  end

  -- `CMND_VRFW_CARD_BOX_SHEET(card id)`: what the boxed card's stored record holds (VRFW.card_box.sheet), or why not.
  function Commands.sheet(card_id)
    local sheet, why = Box.sheet(tostring(card_id or ""))
    if type(sheet) ~= "table" then
      info("sheet of " .. tostring(card_id) .. " not read: " .. tostring(why))
      return tostring(why)
    end
    return sheet
  end

  -- `CMND_VRFW_CARD_BOX_NOTICE()`: the waiting bank-full notice: its number (0 = none), "bank_full", the slot and how
  -- many cards wait in the box (VRFW.pending_notice reads it).
  function Commands.notice()
    local number, slot, cards = Box.notice()
    if type(number) ~= "number" or number == 0 then return 0 end
    return number, "bank_full", slot, cards
  end

  -- `CMND_VRFW_CARD_BOX_NOTICE_TAKE(number)`: true for the one menu that shows notice `number`.
  function Commands.take_notice(number)
    return Box.take_notice(tonumber(number) or 0) == true
  end

  -- `CMND_VRFW_CARD_BOX_BANK_OPEN()`: the game's bank lists the boxed cards as virtual characters until BANK_CLOSE (hidden
  -- bank mode, docs/framework/card-box.md §4b); answers how many are listed and how many wait past the reserved handles,
  -- or 0, 0 and why.
  function Commands.bank_open()
    local shown, waiting, why = Box.bank_open()
    if type(shown) ~= "number" then
      info("hidden bank not shown: " .. tostring(why))
      return 0, 0, tostring(why)
    end
    info("hidden bank: " .. shown .. " card(s) listed, " .. tostring(waiting) .. " waiting")
    return shown, waiting or 0
  end

  -- `CMND_VRFW_CARD_BOX_BANK_CLOSE()`: the game's bank lists its own cards again; answers how many boxed cards it listed.
  function Commands.bank_close()
    local n = Box.bank_close()
    info("hidden bank closed: " .. tostring(n) .. " card(s) taken out")
    return n
  end

  -- `CMND_VRFW_CARD_BOX_BANK_ACTIVE()`: true while the game's bank shows boxed cards.
  function Commands.bank_active()
    return Box.bank_active() == true
  end

  -- `CMND_VRFW_CARD_BOX_BANK_CARD(handle)`: the card id, param and level of a shown boxed card; nil for any other
  -- handle.
  function Commands.bank_card(handle)
    local id, param, level = Box.bank_card(tonumber(handle) or 0)
    if id == nil then return nil end
    return id, param, level
  end
end
