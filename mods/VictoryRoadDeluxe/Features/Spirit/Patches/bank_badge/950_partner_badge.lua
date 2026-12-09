-- The Mix pairs on the player bank's cards (Scripts/partner_lock.lua, Menus/partner_badge.toml): the partner's locked set wears its system's plate (on a player's set grid only that set's card; on the full bank his card only when the pair locks his own card, owner 2026-12-02), and in the team dock's bank a card of a pair wears its system's status badge on the card corner. On a player's set grid (VRFW.bank_set_grid) the corner is the set's own: only a set that is a miximax / change build wears its system's badge, his own card none (owner 2026-12-02). Definitions only at load.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VictoryRoadDeluxe.partner_badge = type(VictoryRoadDeluxe.partner_badge) == "table" and VictoryRoadDeluxe.partner_badge or {}
local stem = VRFW.host.stem()
if stem ~= nil and VictoryRoadDeluxe.partner_badge[stem] == nil then
  local Badge = { map = nil, missed = false, uses = nil, uses_missed = false, statuses = {}, systems = {}, cornered = {},
    logged = {} }
  VictoryRoadDeluxe.partner_badge[stem] = Badge
  local ID = "VictoryRoadDeluxe.partner_badge"
  local LOCKS = VRFW.commands.VICTORYROADDELUXE_PARTNER_LOCKS      -- () -> { { card, base, sprite, textId, text, set }, ... }
  local USES = VRFW.commands.VICTORYROADDELUXE_PARTNER_USES        -- () -> { { card, status, order, isPartner, system, statusInTeam }, ... }
  local MIX_BADGE = VRFW.commands.VICTORYROADDELUXE_MIX_BADGE      -- (card) -> status, statusInTeam
  local SYSTEM_BADGE = VRFW.commands.VICTORYROADDELUXE_SYSTEM_BADGE -- (system) -> status, statusInTeam
  local CARD = VRFW.crc32("team00_01_chara_card_for_list")             -- the bank's list cards
  local PLATE = VRFW.crc32("victoryroaddeluxe_partner_badge")          -- the plate layer
  local PLATE_TEXT = VRFW.crc32("_text_plate01")
  local PLATE_SHEET = VRFW.crc32("#/menu/102_team/team11/team11_05/team11_05.g4tx")
  local PLATE_SLOT = VRFW.crc32("kizuna_base01")                       -- the plate quad's sprite slot
  local CORNER_MESH = VRFW.crc32("_icon_teamdock01")
  local CORNER_SHEET = VRFW.crc32("#/menu/102_team/team00/team00_01/<LG>/team00_01.g4tx")
  local CORNER_SLOT = VRFW.crc32("icon_teamdock01")                    -- the mesh's sprite slot, the retail sprite
  local SPRITE_SWAP = VRFW.commands.SET_SPRITE                           -- (layer, sheet, sprite, slot, 0, instance)
  local TEXT = VRFW.commands.SET_MENU_TEXT_STRING                  -- (layer, node, text, instance)
  local TEXT_VISIBLE = VRFW.commands.SET_MENU_TEXT_VISIBLE         -- (layer, node, on, instance)
  local LAYER_VISIBLE = VRFW.commands.SET_LAYER_VISIBLE            -- (layer, instance, on)
  local MESH_VISIBLE = VRFW.commands.SET_MESH_VISIBLE              -- (layer, mesh, on, instance)
  local corners = stem == "chara_bank_menu"                            -- the team dock's bank wears the corner badges

  local log = VRFW.logger.new("VictoryRoadDeluxe partner badge")

  -- A list command's rows by card, each row read by `row_of`; nil while the command does not answer yet.
  local function rows_by_card(command, row_of)
    local list = VRFW.host.command(command)
    if type(list) ~= "table" then
      return nil
    end
    local map = {}
    for _, e in pairs(list) do
      if type(e) == "table" and type(e[1]) == "number" and e[1] ~= 0 then
        map[e[1]] = row_of(e)
      end
    end
    return map
  end

  -- card -> { base, sprite, text_id, text, set } of every locked partner (`set`: the build slot of his card the pair
  -- locks, 0 = his own card; asked again from Step until it answers)
  local function locks()
    if Badge.map == nil then
      Badge.map = rows_by_card(LOCKS, function(e)
        return { base = e[2] or 0, sprite = e[3] or 0, text_id = e[4] or 0, text = e[5],
          set = type(e[6]) == "number" and e[6] or 0 }
      end)
      Badge.missed = Badge.map == nil
    end
    return Badge.map
  end

  -- card -> { status, status_team } of every card of a stored pair, base or partner (asked again from Step until it answers)
  local function uses()
    if Badge.uses == nil then
      Badge.uses = rows_by_card(USES, function(e)
        return { status = type(e[2]) == "number" and e[2] or 0, status_team = type(e[6]) == "number" and e[6] or 0 }
      end)
      Badge.uses_missed = Badge.uses == nil
    end
    return Badge.uses
  end

  -- The status badge of a card: from a stored pair, else from the system of his Mix slot move (0, 0 = none).
  local function status_of(card)
    if type(card) ~= "number" or card == 0 then
      return 0, 0
    end
    local known = Badge.statuses[card]
    if known ~= nil then
      return known[1], known[2]
    end
    local map = uses()
    if map == nil then
      return 0, 0
    end
    local status, status_team = 0, 0
    if map[card] ~= nil then
      status, status_team = map[card].status, map[card].status_team
    else
      local s, t = VRFW.host.command(MIX_BADGE, card)
      status, status_team = type(s) == "number" and s or 0, type(t) == "number" and t or 0
    end
    Badge.statuses[card] = { status, status_team }
    return status, status_team
  end

  -- The status badge of a set card of the set grid, from the set alone: a miximax / change build wears its system's
  -- badge (its in-team form while a team plays the set); his own card, a plain set and «+» wear none (0, 0, false).
  local function set_status(entry)
    local set = entry.set
    if set == nil or not set.locked or type(set.kind) ~= "string" then
      return 0, 0, false
    end
    local known = Badge.systems[set.kind]
    if known == nil then
      local s, t = VRFW.host.command(SYSTEM_BADGE, set.kind)
      known = { type(s) == "number" and s or 0, type(t) == "number" and t or 0 }
      Badge.systems[set.kind] = known
    end
    return known[1], known[2], set.teams ~= nil and #set.teams > 0
  end

  local function word(e)
    if type(e.text) == "string" and e.text ~= "" then
      return e.text
    end
    if e.text_id ~= 0 then
      local s = VRFW.host.text(e.text_id)
      if s ~= "" then
        return s
      end
    end
    return nil
  end

  -- The lock of `card` drawn on the card of set grid entry `entry` (nil on the full bank): the lock belongs to the set the
  -- pair was made with (owner 2026-12-02), so only that set's card wears it; his own card on the grid never wears a mark
  -- (owner 2026-12-02), his card on the full bank only when the pair still locks his own card. nil = no plate.
  local function lock_on(card, entry)
    local map = type(card) == "number" and card ~= 0 and locks() or nil
    local e = map ~= nil and map[card] or nil
    if e == nil then
      return nil
    end
    if e.set == 0 then
      return entry == nil and e or nil
    end
    return entry ~= nil and entry.set ~= nil and entry.set.slot == e.set and e or nil
  end

  -- The plate on list card `instance` (set grid entry `entry`, nil on the full bank): hidden for a free card, a card of
  -- another set or a system without a plate.
  local function paint_plate(instance, card, entry)
    local e = lock_on(card, entry)
    local shown = e ~= nil and e.sprite ~= 0
    if shown then
      VRFW.host.try_menu_command(SPRITE_SWAP, PLATE, PLATE_SHEET, e.sprite, PLATE_SLOT, 0, instance)
      local text = word(e)
      if text ~= nil then
        VRFW.host.try_menu_command(TEXT, PLATE, PLATE_TEXT, text, instance)
      end
      VRFW.host.try_menu_command(TEXT_VISIBLE, PLATE, PLATE_TEXT, text ~= nil, instance)
      if not Badge.logged[card] then
        Badge.logged[card] = true
        log("plate", VRFW.ids.hex_text(card), "base", VRFW.ids.hex_text(e.base), "set", e.set, "instance", instance)
      end
    end
    VRFW.host.try_menu_command(LAYER_VISIBLE, PLATE, instance, shown)
  end

  --- Paints status badge `status` on the corner of list card `instance` (its in-team form while the card plays in a team); 0 gives the slot its retail sprite back.
  --- `in_team` (optional) says whether the card plays in a team; nil asks the game for the player.
  function Badge.paint_corner(instance, card, status, status_team, in_team)
    if status ~= 0 then
      local sprite = status
      if in_team == nil then
        in_team = type(IsCharaInAnyTeam) == "function" and IsCharaInAnyTeam(card) or false
      end
      if status_team ~= 0 and in_team then
        sprite = status_team
      end
      VRFW.host.try_menu_command(SPRITE_SWAP, CARD, CORNER_SHEET, sprite, CORNER_SLOT, 0, instance)
      VRFW.host.try_menu_command(MESH_VISIBLE, CARD, CORNER_MESH, true, instance)
      Badge.cornered[instance] = true
    elseif Badge.cornered[instance] then
      VRFW.host.try_menu_command(SPRITE_SWAP, CARD, CORNER_SHEET, CORNER_SLOT, CORNER_SLOT, 0, instance)
      Badge.cornered[instance] = nil
    end
  end

  -- Every answer asked again (a pair undone in this bank: the caller draws the cards again; the painted corners stay
  -- known so the redraw clears the ones that no longer hold).
  function Badge.forget()
    Badge.map, Badge.missed, Badge.uses, Badge.uses_missed = nil, false, nil, false
    Badge.statuses, Badge.systems, Badge.logged = {}, {}, {}
  end
  VRFW.host.on(stem, "OnInit", { id = ID .. ".init", phase = "before", fn = function()
    Badge.forget()
    Badge.cornered = {}
  end })
  -- A list drawn before the locks or the pairs were answered is drawn again once they are; a filtered set grid is
  -- drawn again through the grid (the game's UpdateList would rebuild the full bank and end the filter).
  -- frame-calls: asks the uses and locks only while a list was drawn before they answered; idle frames call nothing
  VRFW.host.on(stem, "Step", { id = ID .. ".retry", phase = "after", fn = function()
    local redraw = false
    if Badge.uses_missed and uses() ~= nil then
      Badge.statuses, redraw = {}, true
    end
    if Badge.missed and locks() ~= nil then
      redraw = redraw or next(Badge.map) ~= nil
    end
    if not redraw then
      return
    end
    local grid = VRFW.bank_set_grid
    if grid ~= nil and grid.on ~= nil then
      grid.refresh()
    elseif type(UpdateList) == "function" then
      pcall(UpdateList)
    end
  end })
  VRFW.host.on(stem, "UpdateCharaCard", { id = ID .. ".plate", phase = "after", fn = function(_, layer, instance, card)
    if layer ~= CARD or type(instance) ~= "number" then
      return
    end
    local grid = VRFW.bank_set_grid
    local entry = grid ~= nil and grid.card_at(instance) or nil
    paint_plate(instance, card, entry)
    if corners then
      if entry ~= nil then
        Badge.paint_corner(instance, card, set_status(entry))
      else
        Badge.paint_corner(instance, card, status_of(card))
      end
    end
  end })
end
