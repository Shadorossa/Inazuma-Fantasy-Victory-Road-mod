-- A piece of the Spirit page block (spirit_page.lua): the card drawn on the page (cr_ph_skill_detail_info): the band, type
-- icon, name and portrait (cr_ph_face), the Spirit's own move as a move row, its gauges and the armour badge.
  local S = VictoryRoadDeluxe.spirit_page
  local Card = VictoryRoadDeluxe.spirit_card
  local L, G = S.LAYOUT.layers, S.LAYOUT.card

  -- The screen's own SetSkillItemLayerName arguments (recorded from its last call), else the plate's retail setting.
  local function SkillLayerArgs()
    return S.skill_layer_args or {g_useFormationCharaSkillLayer, L.detail, 0, S.SKILL_LAYER_POINT, 0,
      g_useFormationCharaSkillBlankLayer, g_useSkillAIUseMarkLayer}
  end

  -- The options of a move row drawn by VRFW.ui_plates.move_plate: the fill pointed at the row, the screen's setting restored.
  local function MoveRowOptions()
    local a = SkillLayerArgs()
    return {set = S.retail_skill_layer, page = a[2], page_inst = a[3], point = a, restore = a, open = S.open}
  end

  -- Runs the retail fill `fn(...)` with the move detail drawn on the card instead of the retail window.
  function S.fill(fn, ...)
    local a = SkillLayerArgs()
    S.retail_skill_layer(a[1], L.card, 0, a[4], a[5], a[6], a[7])
    local ok, err = pcall(fn, ...)
    S.retail_skill_layer(a[1], a[2], a[3], a[4], a[5], a[6], a[7])
    return ok, err
  end

  -- Hides what the card never shows.
  local function Clean(layer)
    for _, mesh in ipairs({@crc:_sp_win_base01@, @crc:_icon_sp_area_dmy01@, @crc:_icon_sp_area01_off@, @crc:_wlv_base01@, @crc:_ai_use01@}) do
      S.mesh(layer, mesh, false)
    end
    S.locator(layer, @crc:_pos_atc_check01@, false)
    S.locator(layer, @crc:_pos_atc_check02@, false)
  end

  -- Places the card (and everything hung on it: band, move row, gauges) `page_dy` lower than its attach point, so the
  -- band sits at the top of the plate's lower panel. The card's own position is read once and kept, so the offset
  -- never adds up over draws.
  function S.place_card()
    if S.card_base == nil then
      local x, y = VRFW.host.menu_command(@crc:CMND_GET_LAYER_LOCAL_POS@, L.card, 0)
      if type(x) ~= "number" or type(y) ~= "number" then
        return
      end
      S.card_base = {x, y}
    end
    VRFW.host.menu_command(@crc:CMND_SET_LAYER_LOCAL_POS@, L.card, S.card_base[1], S.card_base[2] + G.page_dy, 0, 0)
  end

  -- Fits the band (the header layer and its band quad) inside the lower panel: the header moves `band_dx` right of its
  -- place on the card and the band quad is `band_trim` narrower, so both ends keep an inset from the panel's edges; the
  -- move row and the gauges under it stay where they are. The header's own position is read once per plate.
  function S.place_face()
    if S.face_base == nil then
      local x, y = VRFW.host.menu_command(@crc:CMND_GET_LAYER_LOCAL_POS@, L.face, 0)
      if type(x) ~= "number" or type(y) ~= "number" then
        return
      end
      S.face_base = {x, y}
    end
    VRFW.host.menu_command(@crc:CMND_SET_LAYER_LOCAL_POS@, L.face, S.face_base[1] + G.band_dx, S.face_base[2], 0, 0)
    VRFW.host.menu_command(VRFW.commands.NODE_SIZE, L.face, 0, @crc:_fs_base01@, G.band_width - G.band_trim, G.band_height)
  end

  -- The description's quote bar.
  local function QuoteBar(layer, on)
    S.mesh(layer, @crc:_item_win_line01@, on)
  end

  -- The built layout's spare instances (face, row, tension), read once from the open card.
  function S.read_slots()
    if S.slot_counts ~= nil then
      return S.slot_counts
    end
    if S.exists(L.card) and VRFW.host.menu_command(@crc:CMND_IS_OPEN_LAYER@, L.card, 0) then
      local function PoseY(node)
        local _, y = VRFW.host.menu_command(@crc:CMND_GET_MESH_POSE@, L.card, 0, node)
        return type(y) == "number" and y or nil
      end
      local face1, face3, tension2 = PoseY(@crc:_atc_cr_face01@), PoseY(@crc:_atc_cr_face03@), PoseY(@crc:_atc_cr_tens02@)
      if face1 ~= nil and face3 ~= nil and face1 - face3 > G.spare_faces_min_gap then
        local spare = tension2 ~= nil and face1 - tension2 > G.spare_tension_min_gap and S.exists(L.tension)
        S.slot_counts = {face = 3, row = 3, tension = spare and 2 or 0}
        S.log("spare slots", "tension", S.slot_counts.tension)
        return S.slot_counts
      end
    end
    return {face = 2, row = 1, tension = 0}
  end

  -- The spare instances hidden (faces 1.., rows 1.., tension gauges, badge, pool gauges).
  function S.hide_extras()
    local n = S.read_slots()
    for _, spec in ipairs({{L.face, 1, n.face - 1}, {L.row, 1, n.row - 1}, {L.tension, 0, n.tension - 1}, {L.armour_tag, 0, 0}, {L.peg_pool, 0, 2}}) do
      if S.exists(spec[1]) then
        for i = spec[2], spec[3] do
          S.hide_instance(spec[1], i)
        end
      end
    end
  end

  -- The armour badge of a keshin card.
  local function ArmourTag(skill, chara)
    Card.armour_mark(skill, chara, {layer = L.armour_tag,
      band = {G.band_left + G.band_dx, G.band_top + G.page_dy, G.band_width - G.band_trim, G.band_height},
      prio = G.badge_priority})
  end

  -- The card's header: band, type icon, name and portrait on face instance 0; the panel's own band and name hidden.
  local function Portrait(layer, skill, fusion, mode_change)
    VRFW.host.menu_command(@crc:CMND_SET_MESH_VISIBLE@, layer, @crc:_icon_sp_area_dmy01@, false, 0)
    if not S.exists(L.face) then
      return false
    end
    S.open(L.face, 0)
    S.place_face()
    VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, L.face, 0, false)
    Card.header(L.face, skill, Card.title(S.move_name(skill), fusion, mode_change), 0)
    S.mesh(layer, @crc:_sp_base01@, false)
    S.text_visible(layer, @crc:_text_name01@, false)
    S.text_visible(layer, @crc:_text_area01@, false)
    S.mesh(layer, @crc:_area_base01@, false)
    Card.portrait(L.face, skill, fusion, mode_change, "plate_page", 0)
    VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, L.face, 0, true)
    -- the power («AT» and its number) is not drawn under the portrait
    S.mesh(layer, @crc:_gtxt_cmd_at01@, false)
    VRFW.host.menu_command(VRFW.commands.PRIM_VISIBLE, layer, 0, S.PRIM_POWER, false)
    return true
  end

  -- The keshin's pool as a second gauge right of its move's own (both scaled down), or the move's gauge back in place.
  local function PoolGauge(layer, peg)
    local P = S.LAYOUT.pool_gauge
    local on = peg ~= nil and S.exists(L.peg_pool) and type(VRFW.ui_plates) == "table"
    if not on then
      S.hide_instance(L.peg_pool, 0)
      if S.pool_gauge_on then
        S.pool_gauge_on = false
        VRFW.host.menu_command(VRFW.commands.NODE_POSITION, layer, 0, @crc:_pos_tension01@, 0, G.tension_x)
        VRFW.host.menu_command(VRFW.commands.NODE_SIZE, layer, 0, @crc:_pos_tension01@, 1, 1)
        S.mesh(layer, @crc:_gtxt_tension01@, true)
      end
      return
    end
    local width = P.width * P.scale
    local right = G.band_left + G.band_width - P.right_margin
    local pool_x = right - width
    local move_x = pool_x - P.gap - width
    S.pool_gauge_on = true
    VRFW.host.menu_command(VRFW.commands.NODE_POSITION, layer, 0, @crc:_pos_tension01@, 0, move_x)
    VRFW.host.menu_command(VRFW.commands.NODE_SIZE, layer, 0, @crc:_pos_tension01@, P.scale, P.scale)
    S.mesh(layer, @crc:_gtxt_tension01@, false)
    S.open(L.peg_pool, 0)
    local joint = G.tension_joint
    local line_y = joint[2] + G.spare_row_pitch
    VRFW.host.menu_command(@crc:CMND_SET_LAYER_LOCAL_SCALE@, L.peg_pool, P.scale, P.scale, 1, 0)
    VRFW.host.menu_command(@crc:CMND_SET_LAYER_LOCAL_POS@, L.peg_pool, pool_x - joint[1], line_y - joint[2] + P.dy, 0, 0)
    VRFW.ui_plates.move_plate.tension(L.peg_pool, 0, peg.pool, {scale = peg.pool, look = function(look_layer, inst)
      pcall(Card.peg_look, look_layer, inst, true, peg.kind)
      VRFW.host.menu_command(@crc:CMND_SET_MESH_VISIBLE@, look_layer, @crc:_gtxt_tension01@, false, inst)
    end})
    VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, L.peg_pool, 0, true)
  end

  -- The Spirit's own move as a move row (a miximax: the partner's chosen move) and its gauge; answers whether it shows.
  local function SpiritMove(layer, skill, chara, fusion)
    local need = S.slots.need(chara, skill)
    local ok, move = Card.aura_move(skill)
    if fusion ~= nil then
      ok, move = fusion.move ~= 0, fusion.move
      if fusion.phdl ~= 0 then
        chara = fusion.phdl                -- the partner's element colour, not the «not owned» grey
      end
    end
    if not ok or move == 0 or not S.exists(L.row) or type(SetupCharaSkillItem) ~= "function" or type(VRFW.ui_plates) ~= "table" then
      S.hide_instance(L.row, 0)
      S.locator(layer, @crc:_pos_tension01@, false)
      VRFW.host.menu_command(VRFW.commands.PRIM_VISIBLE, layer, 0, S.PRIM_TENSION, false)
      for i = 1, 10 do
        S.mesh(layer, VRFW.crc32(string.format("_tension_on%02d", i)), false)
      end
      return false
    end
    local o = MoveRowOptions()
    local okf, err
    if need > 0 then
      -- not learned yet: the list row's lock and its learn level, as the technique rows
      o.locked, o.need = true, need
      okf, err = VRFW.ui_plates.move_plate.row(L.row, 0, chara, move, o)
      if okf then
        VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, L.row, 0, true)
      end
    else
      okf, err = VRFW.ui_plates.move_plate.fill(L.row, 0, chara, move, o)
    end
    if not okf then
      S.log("move row failed", string.format("%08X", move), tostring(err))
      return false
    end
    local known, cost = VRFW.host.command(@crc:CMND_GET_SOCCER_SKILL_INFO@, move, 11)
    local scale = nil
    local peg = fusion == nil and Card.peg_info(skill) or nil
    pcall(Card.peg_pool, layer, peg)
    if peg ~= nil then
      known, cost, scale = true, peg.cost, peg.pool
    end
    if known and type(cost) == "number" then
      VRFW.ui_plates.move_plate.tension(layer, 0, cost, {scale = scale, teams = table.pack(S.team_info(), 255),
        look = function(look_layer, inst)
          pcall(Card.peg_look, look_layer, inst, peg ~= nil, peg and peg.kind)
        end})
    end
    return true
  end

  -- The miximax of card `chara` ({partner, move, chara, phdl, face, name}), nil without one.
  local function Fusion(chara)
    local exists, partner, move, _, partner_chara, _, partner_hdl =
      VRFW.host.command(@crc:CMND_VICTORYROADDELUXE_MIXIMAX_FUSION_GET@, chara)
    if exists ~= true then
      return nil
    end
    local f = {partner = partner or 0, move = move or 0, chara = partner_chara or 0}
    if type(partner_hdl) == "number" and partner_hdl ~= 0 then
      f.phdl = partner_hdl
    else
      local handle = VRFW.host.command(@crc:CMND_VICTORYROADDELUXE_MIXIMAX_GET@, chara)
      f.phdl = type(handle) == "number" and handle or 0
    end
    local face = VRFW.host.command(VRFW.commands.PARAM_TO_CHARA, f.partner)
    f.face = (type(face) == "number" and face ~= 0) and face or f.chara
    return f
  end

  -- Draws card `skill` of card `chara`; answers true, or false and why.
  function S.show_skill(skill, chara)
    local layer = L.card
    if not S.exists(layer) or type(SetupPersonalPlateSkillDetailInfo) ~= "function" or S.retail_skill_layer == nil then
      return false, "no card layer"
    end
    S.open(layer, 0)
    S.locator(layer, @crc:_pos_tension01@, true)
    S.locator(layer, @crc:_pos_at01@, true)
    local ok, err = S.fill(SetupPersonalPlateSkillDetailInfo, skill, chara, nil, S.team_info(), nil, true)
    if not ok then
      return false, err
    end
    if VRFW.host.menu_command(@crc:CMND_IS_LAYER_VISIBLE@, layer, 0) ~= true then
      return false, "card not shown"    -- a miximax card's first fill after the page opens can leave it hidden
    end
    S.place_card()
    Clean(layer)
    local fusion = S.slots.is_fusion(skill) and Fusion(chara) or nil
    local mode_change = fusion == nil and Card.mc_get(chara, skill) or nil
    if not Portrait(layer, skill, fusion, mode_change) then
      local band = Card.band(skill)
      if band ~= nil then
        VRFW.host.menu_command(VRFW.commands.SET_SPRITE, layer, S.LAYOUT.atlases.team00_30, band, @crc:sp_base01@, 0, 0)
      end
      S.mesh(layer, @crc:_sp_base01@, true)
      local name = S.move_name(skill)
      if name ~= nil then
        VRFW.host.menu_command(@crc:CMND_SET_MENU_TEXT_STRING@, layer, @crc:_text_name01@, name, 0)
      end
      S.text_visible(layer, @crc:_text_area01@, false)
      S.mesh(layer, @crc:_area_base01@, false)
    end
    local row = SpiritMove(layer, skill, chara, fusion)
    S.hide_extras()
    local own = fusion == nil and mode_change == nil
    local peg = own and Card.peg_info(skill) or nil
    S.hide_instance(L.peg_pool, 0)
    PoolGauge(layer, row and peg or nil)
    ArmourTag(own and skill or 0, chara)
    -- the card and its move only: no description and no quote bar
    VRFW.host.menu_command(@crc:CMND_SET_MENU_TEXT_STRING@, layer, @crc:_text_flavor01@, "", 0)
    QuoteBar(layer, false)
    return true
  end

  -- Draws the empty card (no Spirit and no Mix): the card's band, where a Spirit's band shows (the header layer cr_ph_face,
  -- inside the plate's lower panel), with the retail empty-slot sprite and the page's «no hyper move» name. The card
  -- layer's own band (the retail window's, across the model's waist) stays hidden, as on a filled card.
  function S.show_empty()
    S.hide_extras()
    local layer = L.card
    if not S.exists(layer) or not S.exists(L.face) then
      return false
    end
    S.open(layer, 0)
    S.open(L.face, 0)
    S.place_face()
    S.place_card()
    VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, layer, 0, false)
    VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, L.face, 0, false)
    S.hide_instance(L.row, 0)
    S.mesh(layer, @crc:_sp_base01@, false)
    S.text_visible(layer, @crc:_text_name01@, false)
    VRFW.host.menu_command(@crc:CMND_SET_MENU_TEXT_STRING@, layer, @crc:_text_flavor01@, "", 0)
    VRFW.host.menu_command(@crc:CMND_SET_MENU_TEXT_STRING@, layer, @crc:_text_area01@, "", 0)
    S.text_visible(layer, @crc:_text_area01@, false)
    for _, mesh in ipairs({@crc:_area_base01@, @crc:_gtxt_longshoot01@, @crc:_icon_sp_sub_dmy01@, @crc:_gtxt_cmd_at01@}) do
      S.mesh(layer, mesh, false)
    end
    S.locator(layer, @crc:_pos_tension01@, false)
    S.locator(layer, @crc:_pos_at01@, false)
    VRFW.host.menu_command(VRFW.commands.PRIM_VISIBLE, layer, 0, S.PRIM_TENSION, false)
    VRFW.host.menu_command(VRFW.commands.PRIM_VISIBLE, layer, 0, S.PRIM_POWER, false)
    QuoteBar(layer, false)
    Clean(layer)
    -- the header: the empty-slot band, no type icon, no portrait, the empty name
    VRFW.host.menu_command(VRFW.commands.SET_SPRITE, L.face, S.LAYOUT.atlases.team02_02, @crc:sp_base_blank02@, @crc:fs_base01@, 0, 0)
    S.mesh(L.face, @crc:_fs_base01@, true)
    S.mesh(L.face, @crc:_icon_fs_area_dmy01@, false)
    S.mesh(L.face, Card.FS_MESH, false)
    S.mesh(L.face, Card.CHR_MESH, false)
    VRFW.host.menu_command(@crc:CMND_SET_MENU_TEXT_STRING@, L.face, @crc:_text_fs01@, S.text(S.LAYOUT.texts.empty_name), 0)
    S.text_visible(L.face, @crc:_text_fs01@, true)
    VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, L.face, 0, true)
    VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, layer, 0, true)
    return true
  end
