-- The Spirit / Mix row's card of victoryroaddeluxe_skill_board_menu, ported from CharacterReforged's Hiper panel: the
-- retail aura window of the move's type keeps only its band, type icon, name and portrait (the shared Spirit card
-- pieces, victoryroaddeluxe_spirit_hud/spirit_card.lua: a mode change names and shows its partner, a miximax its
-- partner); the Spirit's own move is the move panel's row with its gauge in the PEG / SP look, and a Spirit with a
-- pool shows the pool as a second gauge beside it. A miximax shows the move the partner passed on, coloured as the
-- partner's, and its Best Match tag. Layout: skill_board_layout.toml [aura_card] and [pool].
do
  local Card = VictoryRoadDeluxe.spirit_card
  local CARD = DETAIL.aura_card
  local BEST_MATCH = @crc:VictoryRoadDeluxe.SkillBoardBestMatch@

  -- The card pieces name a mode change's partner from this screen's own store.
  Card.change_partner = function(card)
    local exists, param, character, handle, label, in_team = VRFW.host.command(SPIRIT.CHANGE_GET, card)
    if exists ~= true or type(param) ~= "number" or param == 0 then
      return nil
    end
    return param, character, handle, label, in_team
  end

  -- The shown player's miximax when `move` is the Mix slot's miximax entry: {partner, move, chara, phdl, face, best,
  -- inactive} (inactive: the reason the match gives him no fusion, "" while it does).
  local function fusion_of(move)
    local _, _, carrier = VRFW.host.command(SPIRIT.SLOT_OF, move)
    if carrier ~= CARRIER.MIXIMAX then
      return nil
    end
    local exists, partner, passed, _, partner_chara, best, partner_handle, _, _, in_team, element =
      VRFW.host.command(@crc:CMND_VICTORYROADDELUXE_MIXIMAX_FUSION_GET@, chara)
    if exists ~= true then
      return nil
    end
    local f = {partner = partner or 0, move = VRFW.ids.unsigned(passed or 0), chara = partner_chara or 0, best = best == true,
      phdl = type(partner_handle) == "number" and partner_handle or 0, element = tonumber(element) or 0,
      inactive = type(in_team) == "string" and in_team or ""}
    if f.phdl == 0 then
      local handle = VRFW.host.command(SPIRIT.MIXIMAX_GET, chara)
      f.phdl = type(handle) == "number" and handle or 0
    end
    local face = VRFW.host.command(VRFW.commands.PARAM_TO_CHARA, f.partner)
    f.face = (type(face) == "number" and face ~= 0) and face or f.chara
    return f
  end

  -- The pool of the Spirit as a full gauge on the panel's second instance; answers whether it shows.
  local function pool_gauge(peg, open)
    local panel, instance = DETAIL.layers.panel, DETAIL.pool.instance
    if peg == nil then
      if VRFW.host.layers.open(panel, instance) then
        funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, panel, instance, false)
      end
      return false
    end
    open(panel, instance)
    set_parts(panel, DETAIL.panel, false, instance)
    VRFW.ui_plates.move_plate.tension(panel, instance, peg.pool, {scale = peg.pool, look = function(layer, inst)
      pcall(Card.peg_look, layer, inst, true, peg.kind)
    end})
    funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, panel, instance, true)
    return true
  end

  -- The level move `move` has for `owner` (the special move levels' store; a miximax's passed move: the partner's), nil
  -- while the levels are off: the plate draws that grade, not the one of a list the move may not be on.
  local function stored_grade(owner, move)
    local _, grade = VRFW.host.command(@crc:CMND_VICTORYROADDELUXE_HISSATSU_USES@, owner, move)
    if type(grade) == "number" and grade >= 0 then
      return grade
    end
    return nil
  end

  -- The panel's row: `move` owned by `owner` (the base when the owner's fill fails) and its gauge, in the PEG look when
  -- `peg` is the Spirit's pool; no move: no row and no gauge at all. `graded`: drawn at the owner's stored grade.
  local function card_move(move, owner, peg, team_info, open, graded)
    local L = DETAIL.layers
    if move == 0 then
      funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, L.panel_row, 0, false)
      VRFW.move_badges.sync_row(L.panel_row, 0)
      VRFW.ui_plates.move_plate.tension_off(L.panel, 0)
      return false
    end
    local options = {page = L.panel, open = open, grade = graded and stored_grade(owner, move) or nil}
    local filled, why = VRFW.ui_plates.move_plate.fill(L.panel_row, 0, owner, move, options)
    if not filled and owner ~= chara then
      options.grade = graded and stored_grade(chara, move) or nil
      filled, why = VRFW.ui_plates.move_plate.fill(L.panel_row, 0, chara, move, options)
    end
    if not filled then
      Board.log("spirit card move not drawn", VRFW.ids.hex_text(move), tostring(why))
      return false
    end
    local known, cost = funcLuaCommand(@crc:CMND_GET_SOCCER_SKILL_INFO@, move, DETAIL.panel.cost_field)
    local gauge = {teams = table.pack(team_info, 255), look = function(layer, inst)
      pcall(Card.peg_look, layer, inst, peg ~= nil, peg and peg.kind)
    end}
    if peg ~= nil then
      known, cost, gauge.scale = true, peg.cost, peg.pool
    end
    VRFW.ui_plates.move_plate.tension(L.panel, 0, (known and type(cost) == "number") and cost or nil, gauge)
    return true
  end

  -- A miximax's band: the Mix-Max band of the partner's element, else of the passed move's.
  local function fusion_band(window, f)
    local bands = Card.BANDS[CARD.fusion_type]
    local element = f.element
    if bands[element] == nil then
      local _, move_element = funcLuaCommand(@crc:CMND_GET_SOCCER_SKILL_INFO@, f.move, CARD.element_field)
      element = move_element
    end
    local band = bands[element] or bands[1]
    funcLuaMenuCommand(VRFW.commands.SET_SPRITE, window, Card.TEX_T30, band, @crc:fs_base01@, 0, 0)
  end

  --- Draws the Spirit / Mix row's card of `move` (the focused half's); answers whether it shows.
  function Board.spirit_panel(move, team_info, open)
    local L = DETAIL.layers
    local f = fusion_of(move)
    local _, aura_type = funcLuaCommand(@crc:CMND_GET_SOCCER_SKILL_INFO@, move, CARD.aura_type_field)
    local window = AURA_LAYER[f ~= nil and CARD.fusion_type or aura_type]
    if window == nil or not funcLuaMenuCommand(@crc:CMND_IS_EXIST_LAYER@, window)
        or not funcLuaMenuCommand(@crc:CMND_IS_EXIST_LAYER@, L.panel) then
      return false
    end
    open(window)
    Board.detail_aura_place(window)
    local page = AURA_DESCRIPTION_PAGE[aura_type] or 0
    if type(WarpAuraSkillDetailInfoPageIdx) == "function" then
      local warped, to = pcall(WarpAuraSkillDetailInfoPageIdx, page, aura_type, move)
      if warped and type(to) == "number" then
        page = to
      end
    end
    UpdateAuraSkillDetailInfo(move, chara, nil, team_info, page, true)
    set_parts(window, CARD, false)
    local name = VRFW.ui_plates.move_plate.name(move)
    local mode_change = f == nil and Card.mc_get(chara, move) or nil
    Card.header(window, move, Card.title(name, f, mode_change), 0)
    if f ~= nil then
      fusion_band(window, f)
    end
    Card.portrait(window, move, f, mode_change, "skill_panel", 0)
    funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, window, 0, true)
    -- the panel: the Spirit's own move (a miximax: the passed move, the partner's) and the gauges
    open(L.panel)
    set_parts(L.panel, DETAIL.panel, false)
    -- the tag left of the portrait: why the match gives him no fusion (the partner plays the locked set beside him), else
    -- the Best Match tag
    local tag = f ~= nil and f.inactive ~= "" and f.inactive or (f ~= nil and f.best and Board.text(BEST_MATCH)) or ""
    funcLuaMenuCommand(VRFW.commands.NODE_VISIBLE, L.panel, CARD.best_locator, tag ~= "", 0)
    funcLuaMenuCommand(@crc:CMND_SET_MENU_TEXT_STRING@, L.panel, CARD.best_text, tag, 0)
    funcLuaMenuCommand(VRFW.commands.TEXT_VISIBLE, L.panel, CARD.best_text, tag ~= "", 0)
    local peg, shown_move, owner = nil, 0, chara
    if f ~= nil then
      shown_move, owner = f.move, f.phdl ~= 0 and f.phdl or chara
    else
      local has_move, aura_move = Card.aura_move(move)
      shown_move = has_move and aura_move or 0
      peg = Card.peg_info(move)
    end
    local row = card_move(shown_move, owner, peg, team_info, open, f ~= nil)
    pcall(Card.peg_pool, L.panel, peg)
    local pool = row and pool_gauge(peg, open)
    if not pool then
      pool_gauge(nil, open)
    end
    Board.detail_tension_place(pool)
    funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, L.panel, 0, true)
    return true
  end
end
