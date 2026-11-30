-- The Mix pairs on the player bank's cards (Scripts/partner_lock.lua, Menus/partner_badge.toml): the partner's card wears its system's plate, and in the team dock's bank a card of a pair wears its system's status badge on the card corner. Definitions only at load.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VictoryRoadDeluxe.partner_badge = type(VictoryRoadDeluxe.partner_badge) == "table" and VictoryRoadDeluxe.partner_badge or {}
local stem = VRFW.host.stem()
if stem ~= nil and VictoryRoadDeluxe.partner_badge[stem] == nil then
  local Badge = { map = nil, missed = false, uses = nil, uses_missed = false, statuses = {}, cornered = {}, logged = {} }
  VictoryRoadDeluxe.partner_badge[stem] = Badge
  local ID = "VictoryRoadDeluxe.partner_badge"
  local LOCKS = VRFW.crc32("CMND_VICTORYROADDELUXE_PARTNER_LOCKS")      -- () -> { { card, base, sprite, textId, text }, ... }
  local USES = VRFW.crc32("CMND_VICTORYROADDELUXE_PARTNER_USES")        -- () -> { { card, status, order, isPartner, system, statusInTeam }, ... }
  local MIX_BADGE = VRFW.crc32("CMND_VICTORYROADDELUXE_MIX_BADGE")      -- (card) -> status, statusInTeam
  local TEXT_GET = VRFW.crc32("CMND_TEXT_GET")                          -- (text id) -> text
  local CARD = VRFW.crc32("team00_01_chara_card_for_list")             -- the bank's list cards
  local PLATE = VRFW.crc32("victoryroaddeluxe_partner_badge")          -- the plate layer
  local PLATE_TEXT = VRFW.crc32("_text_plate01")
  local PLATE_SHEET = VRFW.crc32("#/menu/102_team/team11/team11_05/team11_05.g4tx")
  local PLATE_SLOT = VRFW.crc32("kizuna_base01")                       -- the plate quad's sprite slot
  local CORNER_MESH = VRFW.crc32("_icon_teamdock01")
  local CORNER_SHEET = VRFW.crc32("#/menu/102_team/team00/team00_01/<LG>/team00_01.g4tx")
  local CORNER_SLOT = VRFW.crc32("icon_teamdock01")                    -- the mesh's sprite slot, the retail sprite
  local SPRITE_SWAP = VRFW.commands.SET_SPRITE                           -- (layer, sheet, sprite, slot, 0, instance)
  local TEXT = VRFW.crc32("CMND_SET_MENU_TEXT_STRING")                  -- (layer, node, text, instance)
  local TEXT_VISIBLE = VRFW.crc32("CMND_SET_MENU_TEXT_VISIBLE")         -- (layer, node, on, instance)
  local LAYER_VISIBLE = VRFW.crc32("CMND_SET_LAYER_VISIBLE")            -- (layer, instance, on)
  local MESH_VISIBLE = VRFW.crc32("CMND_SET_MESH_VISIBLE")              -- (layer, mesh, on, instance)
  local corners = stem == "chara_bank_menu"                            -- the team dock's bank wears the corner badges

  local logger
  local function log(...)
    logger = logger or VRFW.logger.new("VictoryRoadDeluxe partner badge")
    logger(...)
  end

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

  -- card -> { base, sprite, text_id, text } of every locked partner (asked again from Step until it answers)
  local function locks()
    if Badge.map == nil then
      Badge.map = rows_by_card(LOCKS, function(e)
        return { base = e[2] or 0, sprite = e[3] or 0, text_id = e[4] or 0, text = e[5] }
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

  local function word(e)
    if type(e.text) == "string" and e.text ~= "" then
      return e.text
    end
    if e.text_id ~= 0 then
      local s = VRFW.host.command(TEXT_GET, e.text_id)
      if type(s) == "string" and s ~= "" then
        return s
      end
    end
    return nil
  end

  -- The plate on list card `instance`: hidden for a free card or a system without a plate.
  local function paint_plate(instance, card)
    local map = type(card) == "number" and card ~= 0 and locks() or nil
    local e = map ~= nil and map[card] or nil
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
        log("plate", VRFW.ids.hex_text(card), "base", VRFW.ids.hex_text(e.base), "instance", instance)
      end
    end
    VRFW.host.try_menu_command(LAYER_VISIBLE, PLATE, instance, shown)
  end

  --- Paints status badge `status` on the corner of list card `instance` (its in-team form while the card plays in a team); 0 gives the slot its retail sprite back.
  function Badge.paint_corner(instance, card, status, status_team)
    if status ~= 0 then
      local sprite = status
      if status_team ~= 0 and type(IsCharaInAnyTeam) == "function" and IsCharaInAnyTeam(card) then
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

  VRFW.host.on(stem, "OnInit", { id = ID .. ".init", phase = "before", fn = function()
    Badge.map, Badge.missed, Badge.uses, Badge.uses_missed = nil, false, nil, false
    Badge.statuses, Badge.cornered, Badge.logged = {}, {}, {}
  end })
  -- A list drawn before the locks or the pairs were answered is drawn again once they are.
  -- frame-calls: asks the uses and locks only while a list was drawn before they answered; idle frames call nothing
  VRFW.host.on(stem, "Step", { id = ID .. ".retry", phase = "after", fn = function()
    local redraw = false
    if Badge.uses_missed and uses() ~= nil then
      Badge.statuses, redraw = {}, true
    end
    if Badge.missed and locks() ~= nil then
      redraw = redraw or next(Badge.map) ~= nil
    end
    if redraw and type(UpdateList) == "function" then
      pcall(UpdateList)
    end
  end })
  VRFW.host.on(stem, "UpdateCharaCard", { id = ID .. ".plate", phase = "after", fn = function(_, layer, instance, card)
    if layer ~= CARD or type(instance) ~= "number" then
      return
    end
    paint_plate(instance, card)
    if corners then
      Badge.paint_corner(instance, card, status_of(card))
    end
  end })
end
