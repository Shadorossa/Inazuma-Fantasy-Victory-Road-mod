-- A piece of the Spirit page block (spirit_page.lua): the card drawn on the page (cr_ph_skill_detail_info) as two halves
-- side by side (owner 2026-12-05, variant C): the Spirit on the left, the Mix on the right, each a cut band with its type
-- icon, name and portrait (cr_ph_face instance 0 / 1), its own move as a move row (cr_ph_move_row instance 0 / 1) and its
-- gauges (victoryroaddeluxe_spirit_peg_pool instances). The card window itself is only the anchor the halves hang on and
-- the line that says why a miximax gives no fusion. The bars are cut, never scaled (cut.lua).
  local S = VictoryRoadDeluxe.spirit_page
  local Card = VictoryRoadDeluxe.spirit_card
  local L, G, H, P = S.LAYOUT.layers, S.LAYOUT.card, S.LAYOUT.halves, S.LAYOUT.pool_gauge
  local SPIRIT, MIX = 0, 1                       -- the halves: the face and row instance each one draws on
  local GAUGES = {P.spirit_cost, P.spirit_pool, P.mix_cost}

  -- The screen's own SetSkillItemLayerName arguments (VRFW.skill_item_layer, recorded from its last call), else the
  -- plate's retail setting.
  local function SkillLayerArgs()
    return VRFW.skill_item_layer.get() or {g_useFormationCharaSkillLayer, L.detail, 0, S.SKILL_LAYER_POINT, 0,
      g_useFormationCharaSkillBlankLayer, g_useSkillAIUseMarkLayer}
  end

  -- The options of a move row drawn by VRFW.ui_plates.move_plate: the fill pointed at the row with the screen's own
  -- arguments (the plate puts the screen's setting back after it), S.open, which leaves the row to the plate (it opens and closes with the screen, never by hand), and no show of its
  -- own: the fill repaints at every setup of the row, and only the page shows it (S.show_instance).
  local function MoveRowOptions()
    local a = SkillLayerArgs()
    return {page = a[2], page_inst = a[3], point = a, open = S.open, show = false}
  end

  -- Runs the retail fill `fn(...)` with the move detail drawn on the card instead of the retail window.
  function S.fill(fn, ...)
    local a = SkillLayerArgs()
    VRFW.skill_item_layer.set(a[1], L.card, 0, a[4], a[5], a[6], a[7])
    local ok, err = pcall(fn, ...)
    VRFW.skill_item_layer.set(a[1], a[2], a[3], a[4], a[5], a[6], a[7])
    return ok, err
  end

  -- Hides what the card never shows: its window, its own band, name and kind, its power and its gauge (each half draws
  -- its own), and its quote bar.
  local function Clean(layer)
    for _, mesh in ipairs({@crc:_sp_win_base01@, @crc:_icon_sp_area_dmy01@, @crc:_icon_sp_area01_off@, @crc:_wlv_base01@,
        @crc:_ai_use01@, @crc:_sp_base01@, @crc:_area_base01@, @crc:_gtxt_cmd_at01@, @crc:_gtxt_longshoot01@,
        @crc:_icon_sp_sub_dmy01@, @crc:_item_win_line01@}) do
      S.mesh(layer, mesh, false)
    end
    for _, node in ipairs({@crc:_pos_atc_check01@, @crc:_pos_atc_check02@, @crc:_pos_tension01@, @crc:_pos_at01@}) do
      S.locator(layer, node, false)
    end
    S.text_visible(layer, @crc:_text_name01@, false)
    S.text_visible(layer, @crc:_text_area01@, false)
    VRFW.host.menu_command(VRFW.commands.PRIM_VISIBLE, layer, 0, S.PRIM_TENSION, false)
    VRFW.host.menu_command(VRFW.commands.PRIM_VISIBLE, layer, 0, S.PRIM_POWER, false)
  end

  -- The layout place of instance `inst` of the page's layer `layer` (read once per plate, S.bases reset at the status
  -- base setup), so a move never adds up over draws.
  local function Base(layer, inst)
    S.bases = S.bases or {}
    local key = layer * 4 + inst
    if S.bases[key] == nil then
      local x, y = VRFW.host.menu_command(@crc:CMND_GET_LAYER_LOCAL_POS@, layer, inst)
      if type(x) ~= "number" or type(y) ~= "number" then
        return nil
      end
      S.bases[key] = {x, y}
    end
    return S.bases[key]
  end

  -- Moves instance `inst` of layer `layer` by (dx, dy) from its layout place.
  local function Place(layer, inst, dx, dy)
    local base = Base(layer, inst)
    if base ~= nil then
      VRFW.host.menu_command(@crc:CMND_SET_LAYER_LOCAL_POS@, layer, base[1] + dx, base[2] + dy, 0, inst)
    end
  end

  -- The left edge of half `half` in the card's frame.
  local function HalfX(half)
    return H.left + half * (S.cut.band_width() + H.gap)
  end

  -- Places the card (and everything hung on it: bands, move rows, gauges) `page_dy` lower than its attach point, so the
  -- bands sit at the top of the plate's lower panel.
  function S.place_card()
    Place(L.card, 0, 0, G.page_dy)
  end

  -- Places half `half`'s band (face instance `half`) and move row (row instance `half`) side by side on one line: each
  -- instance hangs on its own joint of the card (one under the other), so it moves to its half's left edge and to the
  -- first instance's line.
  local function PlaceHalf(half)
    local face = G.face_joints[half + 1]
    Place(L.face, half, HalfX(half) - G.band_left - face[1], -face[2])
    local row = G.row_joints[half + 1]
    Place(L.row, half, HalfX(half) - G.row_left - row[1], H.row_y - row[2])
  end

  -- Gauge instance `inst` at left edge `x` on the gauges' line, at the gauges' scale (every instance hangs on one joint).
  local function PlaceGauge(inst, x)
    VRFW.host.menu_command(@crc:CMND_SET_LAYER_LOCAL_SCALE@, L.peg_pool, P.scale, P.scale, 1, inst)
    VRFW.host.menu_command(@crc:CMND_SET_LAYER_LOCAL_POS@, L.peg_pool, x - G.pool_joint[1], H.gauge_y - G.pool_joint[2], 0, inst)
  end

  -- Hides half `half` (band, move row and its badges, its gauges).
  local function HideHalf(half)
    S.hide_instance(L.face, half)
    S.hide_instance(L.row, half)
    pcall(VRFW.move_badges.sync_row, L.row, half)
    if half == SPIRIT then
      S.hide_instance(L.peg_pool, P.spirit_cost)
      S.hide_instance(L.peg_pool, P.spirit_pool)
      S.hide_instance(L.armour_tag, 0)
    else
      S.hide_instance(L.peg_pool, P.mix_cost)
    end
  end

  -- Everything of the card hidden but the card window (the halves, gauges and badge); the page's state follows.
  function S.hide_extras()
    for half = SPIRIT, MIX do
      S.hide_instance(L.face, half)
      S.hide_instance(L.row, half)
    end
    for _, inst in ipairs(GAUGES) do
      S.hide_instance(L.peg_pool, inst)
    end
    S.hide_instance(L.armour_tag, 0)
  end

  -- The armour badge of a keshin, centred under the Spirit band.
  local function ArmourTag(skill, chara)
    Card.armour_mark(skill, chara, {layer = L.armour_tag,
      band = {HalfX(SPIRIT), G.band_top + G.page_dy, S.cut.band_width(), G.band_height},
      prio = G.badge_priority, show = S.show_instance})
  end

  -- The miximax of card `chara` ({partner, move, chara, phdl, face, name, inactive}; inactive: the reason the match gives
  -- him no fusion, "" while it does), nil without one.
  local function Fusion(chara)
    local exists, partner, move, _, partner_chara, _, partner_hdl, _, _, in_team =
      VRFW.host.command(@crc:CMND_VICTORYROADDELUXE_MIXIMAX_FUSION_GET@, chara)
    if exists ~= true then
      return nil
    end
    local f = {partner = partner or 0, move = move or 0, chara = partner_chara or 0,
      inactive = type(in_team) == "string" and in_team or ""}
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

  -- The band's name of a half: a miximax names its aura kind («Miximax», [kind_texts]), not its carrier move, whose
  -- name («Miximax Trans», shared with the match's move telop) ran over the portrait (owner 2026-12-06); else the move's
  -- name (a change mode's with its partner, Card.title).
  local function BandName(skill, fusion, mode_change)
    local kind = fusion ~= nil and S.kind_text(skill) or ""
    if kind ~= "" then
      return kind
    end
    return Card.title(S.move_name(skill), fusion, mode_change)
  end

  -- Half `half`'s header: its cut band, type icon, name and portrait.
  local function Header(half, skill, fusion, mode_change)
    PlaceHalf(half)
    Card.header(L.face, skill, BandName(skill, fusion, mode_change), half)
    Card.portrait(L.face, skill, fusion, mode_change, "plate_page", half)
    S.show_instance(L.face, half, true)
  end

  -- The empty half: the empty band (the retail empty-slot sprite, cut like every band) and the page's «no hyper move»
  -- name; no type icon, portrait, row or gauge.
  local function EmptyHalf(half)
    HideHalf(half)
    PlaceHalf(half)
    VRFW.host.menu_command(VRFW.commands.SET_SPRITE, L.face, S.LAYOUT.atlases.team02_02, @crc:sp_base_blank02@, @crc:fs_base01@, 0, half)
    VRFW.host.menu_command(@crc:CMND_SET_MESH_VISIBLE@, L.face, @crc:_fs_base01@, true, half)
    for _, mesh in ipairs({@crc:_icon_fs_area_dmy01@, Card.FS_MESH, Card.CHR_MESH}) do
      VRFW.host.menu_command(@crc:CMND_SET_MESH_VISIBLE@, L.face, mesh, false, half)
    end
    VRFW.host.menu_command(@crc:CMND_SET_MENU_TEXT_STRING@, L.face, @crc:_text_fs01@, S.text(S.LAYOUT.texts.empty_name), half)
    VRFW.host.menu_command(VRFW.commands.TEXT_VISIBLE, L.face, @crc:_text_fs01@, true, half)
    S.show_instance(L.face, half, true)
  end

  -- Half `half`'s move as a move row (a miximax: the partner's chosen move); answers the move, 0 when none shows.
  local function MoveRow(half, skill, chara, need, fusion)
    local ok, move = Card.aura_move(skill)
    if fusion ~= nil then
      ok, move = fusion.move ~= 0, fusion.move
      if fusion.phdl ~= 0 then
        chara = fusion.phdl                -- the partner's element colour, not the «not owned» grey
      end
    end
    if not ok or move == 0 or not S.exists(L.row) or type(SetupCharaSkillItem) ~= "function" or type(VRFW.ui_plates) ~= "table" then
      S.hide_instance(L.row, half)
      return 0
    end
    local o = MoveRowOptions()
    if fusion ~= nil then
      -- the passed move at the level it keeps (the partner's, special move levels), not a list place it may not have
      local _, grade = VRFW.host.command(@crc:CMND_VICTORYROADDELUXE_HISSATSU_USES@, chara, move)
      if type(grade) == "number" and grade >= 0 then
        o.grade = grade
      end
    end
    local okf, err
    if need > 0 then
      -- not learned yet: the list row's lock and its learn level, as the technique rows
      o.locked, o.need = true, need
      okf, err = VRFW.ui_plates.move_plate.row(L.row, half, chara, move, o)
    else
      okf, err = VRFW.ui_plates.move_plate.fill(L.row, half, chara, move, o)
    end
    if not okf then
      S.log("move row failed", string.format("%08X", move), tostring(err))
      S.hide_instance(L.row, half)
      return 0
    end
    S.show_instance(L.row, half, true)
    VRFW.move_badges.sync_row(L.row, half)       -- the badge slots the fill claimed show with the row
    return move
  end

  -- Gauge instance `inst` at left edge `x`: `cost` on a gauge of `scale` (nil = the team's tension scale) in the PEG /
  -- SP look of `kind` (peg true) or the orange tension look; no «tension» word (the gauges are small: the «T» stays).
  local function Gauge(inst, x, cost, scale, peg, kind)
    if not S.exists(L.peg_pool) or type(VRFW.ui_plates) ~= "table" then
      return
    end
    PlaceGauge(inst, x)
    VRFW.ui_plates.move_plate.tension(L.peg_pool, inst, cost, {scale = scale, teams = table.pack(S.team_info(), 255),
      look = function(look_layer, look_inst)
        pcall(Card.peg_look, look_layer, look_inst, peg, kind)
        VRFW.host.menu_command(@crc:CMND_SET_MESH_VISIBLE@, look_layer, @crc:_gtxt_tension01@, false, look_inst)
      end})
    S.show_instance(L.peg_pool, inst, true)
  end

  -- The gauges of half `half` under its row: the Spirit's move cost at its left and, with a PEG / SP pool, the pool
  -- right of it (PEG look); the Mix's move cost at its right end in the tension look. `peg` = the Spirit's pool.
  local function Gauges(half, move, peg)
    local width = P.width * P.scale
    local left = HalfX(half) + H.gauge_inset
    local known, cost = VRFW.host.command(@crc:CMND_GET_SOCCER_SKILL_INFO@, move, 11)
    if half == MIX then
      S.hide_instance(L.peg_pool, P.mix_cost)
      if known and type(cost) == "number" then
        Gauge(P.mix_cost, HalfX(half) + S.cut.band_width() - H.gauge_inset - width, cost, nil, false, nil)
      end
      return
    end
    S.hide_instance(L.peg_pool, P.spirit_cost)
    S.hide_instance(L.peg_pool, P.spirit_pool)
    if peg ~= nil then
      Gauge(P.spirit_cost, left, peg.cost, peg.pool, true, peg.kind)
      Gauge(P.spirit_pool, left + width + P.gap, peg.pool, peg.pool, true, peg.kind)
    elseif known and type(cost) == "number" then
      Gauge(P.spirit_cost, left, cost, nil, false, nil)
    end
  end

  -- Draws half `half` with move `skill` of card `chara` (`need` = the learn level still needed); answers its miximax.
  local function DrawHalf(half, skill, chara, need)
    local fusion = S.slots.is_fusion(skill) and Fusion(chara) or nil
    local mode_change = fusion == nil and Card.mc_get(chara, skill) or nil
    Header(half, skill, fusion, mode_change)
    local move = MoveRow(half, skill, chara, need, fusion)
    local own = fusion == nil and mode_change == nil
    if half == SPIRIT then
      ArmourTag(own and skill or 0, chara)
    end
    if move == 0 then
      S.hide_instance(L.peg_pool, half == SPIRIT and P.spirit_cost or P.mix_cost)
      if half == SPIRIT then
        S.hide_instance(L.peg_pool, P.spirit_pool)
      end
    else
      Gauges(half, move, (half == SPIRIT and own) and Card.peg_info(skill) or nil)
    end
    return fusion
  end

  -- Draws the card of card `chara` (his halves {aura, mix, aura_need, mix_need}); answers true, or false and why.
  function S.show_card(chara, halves)
    local layer = L.card
    if not S.exists(layer) or not S.exists(L.face) or type(SetupPersonalPlateSkillDetailInfo) ~= "function"
        or type(SetSkillItemLayerName) ~= "function" then
      return false, "no card layer"
    end
    local anchor = halves.aura ~= 0 and halves.aura or halves.mix
    if anchor ~= 0 then
      local ok, err = S.fill(SetupPersonalPlateSkillDetailInfo, anchor, chara, nil, S.team_info(), nil, true)
      if not ok then
        return false, err
      end
      if VRFW.host.menu_command(@crc:CMND_IS_LAYER_VISIBLE@, layer, 0) ~= true then
        return false, "card not shown"  -- a miximax card's first fill after the page opens can leave it hidden
      end
    end
    S.show_instance(layer, 0, true)     -- the page's state follows the fill, kept at later setups
    S.place_card()
    Clean(layer)
    local reason = ""
    if halves.aura ~= 0 then
      DrawHalf(SPIRIT, halves.aura, chara, halves.aura_need or 0)
    else
      EmptyHalf(SPIRIT)
    end
    if halves.mix ~= 0 then
      local fusion = DrawHalf(MIX, halves.mix, chara, halves.mix_need or 0)
      reason = fusion ~= nil and fusion.inactive or ""
    else
      EmptyHalf(MIX)
    end
    -- the description line says why the match gives a miximax no fusion, under the gauges
    if reason ~= "" then
      reason = string.rep("\n", H.reason_skip_lines) .. reason
    end
    VRFW.host.menu_command(@crc:CMND_SET_MENU_TEXT_STRING@, layer, @crc:_text_flavor01@, reason, 0)
    return true
  end
