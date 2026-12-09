-- lua_patch.scope: lazy
-- VRFW.lineup: a team's starters drawn on the team dock's own lineup layers in another screen (docs/framework/lineup.md):
-- the formation frame soccer11_02_formation_frame (its pitch in perspective) and the cards
-- team00_01_chara_card_for_soccer, both rows `from = "team_dock_menu"` of the screen, filled by the game's formation
-- INCLUDE (LUA_SOCCER_FORMATION_MENU_INC, which the screen's script includes) and put into a box of the screen at a scale.
if VRFW.lineup == nil then
  local ids = VRFW.name_ids
  local L = {
    FRAME = ids.soccer11_02_formation_frame,
    CARD = ids.team00_01_chara_card_for_soccer,
    LEADER = ids.team00_01_chara_card_for_leader,   -- the coach's card (optional row of the screen)
    STYLE = ids.team00_12_formation_style,          -- the formation name bar (optional row of the screen)
    STYLE_TEXT = ids._text_formation01, STYLE_BASE = ids._base_formation01,
    STYLE_BLANK = ids._base_formation_blank_stop01, STYLE_FOCUS = ids._focus_formation01,
    STYLE_JOINT = ids._atc_formation01,             -- the frame's joint the bar hangs on in the dock
    -- the frame's formation spots that bound the lineup (layer-local, y up)
    SPAN_TOP = ids._pos_formation01_lu, SPAN_BOTTOM = ids._pos_formation01_ld,
    CARD_ORDER = 550,            -- the cards' draw order in the frame's group, as the contact map's team pages set it
    -- card parts a preview does not show: the seasonal shimmer and the focus frames
    CARD_HIDE = { ids._seasonal_frame_l01, ids._icon_chr_focus_l01, ids._icon_chr_focus_s01 },
  }
  --- Advanced: Namespace: the team dock's lineup layers drawn in another screen.
  VRFW.lineup = L

  local function Menu(...)
    return VRFW.host.menu_command(...)
  end

  -- How many instances of `layer` the screen made (0 when it has none).
  local function Count(layer)
    local n = Menu(VRFW.commands.GET_CREATE_LAYER_NUM, layer)
    return type(n) == "number" and n or 0
  end

  --- Advanced: Readies instance `inst` of a lineup layer at its setup, as the free-match list readies the same layers
  --- (the frame becomes the INCLUDE's formation layer without its level row; a card leaves the frame's locators, takes
  --- the lineup's draw order and loses its focus frames); true when `layer` is one of them.
  function L.setup(layer, inst)
    if layer ~= L.FRAME and layer ~= L.CARD and layer ~= L.LEADER and layer ~= L.STYLE then
      return false
    end
    if layer == L.FRAME then
      if type(SetFormationLayer) == "function" then
        SetFormationLayer(layer)
      end
      -- the plates lib is scope `used`: a screen without it keeps the frame's level row
      local row = type(VRFW.ui_plates) == "table" and VRFW.ui_plates.header_row or nil
      if row ~= nil then
        row.level_off(layer, inst)
        Menu(VRFW.commands.NODE_VISIBLE, layer, row.LEVEL_GROUP, false, inst or 0)
      end
    elseif layer == L.STYLE then
      -- the bar as the dock fills it (rpg_team_dock_menu_inc UpdateFormationText): its base on, the blank base and
      -- the focus off
      Menu(VRFW.commands.ATTACH_CLEAR, layer, inst, false)
      Menu(VRFW.commands.SET_MESH_VISIBLE, layer, L.STYLE_BASE, true, inst or 0)
      Menu(VRFW.commands.SET_MESH_VISIBLE, layer, L.STYLE_BLANK, false, inst or 0)
      Menu(VRFW.commands.SET_MESH_VISIBLE, layer, L.STYLE_FOCUS, false, inst or 0)
      return true
    else
      Menu(VRFW.commands.ATTACH_CLEAR, layer, inst, false)
      Menu(VRFW.commands.LAYER_ORDER, layer, inst, L.CARD_ORDER)
      for _, mesh in ipairs(L.CARD_HIDE) do
        Menu(VRFW.commands.SET_MESH_VISIBLE, layer, mesh, false, inst)
      end
    end
    if type(OnSetupLayerFormationCommon) == "function" then
      OnSetupLayerFormationCommon(layer, inst)
    end
    return true
  end

  --- Advanced: Hides the frame, every card, the coach's card and the formation bar.
  function L.hide()
    VRFW.paint.show(L.FRAME, 0, false)
    for i = 0, Count(L.CARD) - 1 do
      VRFW.paint.show(L.CARD, i, false)
    end
    if Count(L.LEADER) > 0 then
      VRFW.paint.show(L.LEADER, 0, false)
    end
    if Count(L.STYLE) > 0 then
      VRFW.paint.show(L.STYLE, 0, false)
    end
  end

  -- Centre of the lineup on the frame (layer-local y, unscaled): halfway between its top and bottom formation spots.
  local function Middle()
    local _, top = Menu(VRFW.commands.GET_MESH_POSE, L.FRAME, 0, L.SPAN_TOP)
    local _, bottom = Menu(VRFW.commands.GET_MESH_POSE, L.FRAME, 0, L.SPAN_BOTTOM)
    if type(top) ~= "number" or type(bottom) ~= "number" then
      return nil
    end
    return (top + bottom) / 2
  end

  -- Moves instance `inst` of `layer` so that its root sits at (x, y) on screen (layer space, y up).
  local function PutRoot(layer, inst, x, y)
    local gx, gy = Menu(VRFW.commands.LAYER_GLOBAL_POSITION, layer, inst)
    local lx, ly = Menu(VRFW.commands.GET_LAYER_LOCAL_POS, layer, inst)
    gx, gy = type(gx) == "number" and gx or 0, type(gy) == "number" and gy or 0
    lx, ly = type(lx) == "number" and lx or 0, type(ly) == "number" and ly or 0
    Menu(VRFW.commands.SET_LAYER_LOCAL_POS, layer, x - (gx - lx), y - (gy - ly), 0, inst)
  end

  -- The coach's card (o.coach) filled by the INCLUDE as the dock fills it (UpdateLeaderCharaByCharaStHdl), at its place;
  -- hidden when the lineup has no coach.
  local function ShowCoach(o)
    if Count(L.LEADER) == 0 then
      return
    end
    local c = o.coach
    if c == nil or c.handle == nil or c.handle == 0 or type(UpdateLeaderCharaByCharaStHdl) ~= "function" then
      VRFW.paint.show(L.LEADER, 0, false)
      return
    end
    UpdateLeaderCharaByCharaStHdl(c.handle)
    Menu(VRFW.commands.SET_LAYER_LOCAL_SCALE, L.LEADER, c.scale, c.scale, 1, 0)
    PutRoot(L.LEADER, 0, c.x, c.y)
    if o.priority ~= nil then
      Menu(VRFW.commands.SET_DRAW_PRIORITY, L.LEADER, 0, o.priority + 1, true)
    end
    VRFW.paint.show(L.LEADER, 0, true)
  end

  -- The formation name bar (o.formation_name) on the frame's joint where the dock hangs it, at the frame's scale; the
  -- frame's root is at (o.x, root_y).
  local function ShowFormationName(o, root_y, scale)
    if Count(L.STYLE) == 0 then
      return
    end
    local jx, jy = Menu(VRFW.commands.GET_MESH_POSE, L.FRAME, 0, L.STYLE_JOINT)
    if o.formation_name == nil or type(jx) ~= "number" or type(jy) ~= "number" then
      VRFW.paint.show(L.STYLE, 0, false)
      return
    end
    Menu(VRFW.commands.SET_MENU_TEXT_STRING, L.STYLE, L.STYLE_TEXT, o.formation_name, 0)
    Menu(VRFW.commands.SET_LAYER_LOCAL_SCALE, L.STYLE, scale, scale, 1, 0)
    PutRoot(L.STYLE, 0, o.x + jx * scale, root_y + jy * scale)
    if o.priority ~= nil then
      Menu(VRFW.commands.SET_DRAW_PRIORITY, L.STYLE, 0, o.priority + 1, true)
    end
    VRFW.paint.show(L.STYLE, 0, true)
  end

  --- Advanced: Draws a lineup with its centre at (x, y) (layer space, y up) at `scale`: o.formation, o.uniform and
  --- o.starters = { { handle, position, level, captain } } (an empty list draws the pitch alone); o.priority = the
  --- frame's draw priority over the screen's own plates (the cards one above), nil = the dock's; o.card_scale = the
  --- cards' size against the pitch's (nil = 1). The INCLUDE places the cards on the frame at its own size with the
  --- cards at o.card_scale (so a formation card spread, VRFW.card_layout.spread, solves them at that size); their
  --- places are then scaled round the centre with the frame, their sizes by scale x card_scale.
  --- The pitch's size and place come from (x, y) and `scale` alone, never from who is on it: a team of 11, 8 or 1
  --- starters, or none, gets the same pitch, a missing starter's slot left empty. Call it only once the frame and the
  --- cards are open, and again after any later open of theirs: an open puts them back at the layout's place
  --- (docs/framework/lineup.md §2). False when the screen lacks the layers, the frame's spots or the INCLUDE.
  --- Optional, for a whole team as the dock shows it: o.bench = { members = { { handle, position (a bench slot, its card
  --- instance), level, captain } }, x, y (the first card's centre, layer space, y up), step (px down to the next card),
  --- step_x (optional, px right to the next card: a row instead of a column when step is 0), scale }; o.coach = { handle, x, y, scale } on the coach's card (layer team00_01_chara_card_for_leader);
  --- o.formation_name = the text of the formation name bar (layer team00_12_formation_style) hung where the dock hangs
  --- it (the frame's joint _atc_formation01). Each needs its layer row in the screen, else it is left out.
  function L.show(o)
    local scale, card_scale = o.scale or 1, o.card_scale or 1
    local middle = Middle()
    if middle == nil or type(UpdateMainMemberIcomFormationPos) ~= "function"
        or type(UpdateMemberCharaIconInfoByChrStHdl) ~= "function" then
      return false
    end
    -- the frame at its own size first: the INCLUDE reads its spots to place the cards
    Menu(VRFW.commands.SET_LAYER_LOCAL_SCALE, L.FRAME, 1, 1, 1, 0)
    PutRoot(L.FRAME, 0, o.x, o.y - middle)
    if o.priority ~= nil then
      Menu(VRFW.commands.SET_DRAW_PRIORITY, L.FRAME, 0, o.priority, true)
    end
    VRFW.paint.show(L.FRAME, 0, true)
    local cards, shown = Count(L.CARD), {}
    if #o.starters > 0 then
      -- the cards at their size on the frame before the INCLUDE places them: the placement reads it
      for i = 0, cards - 1 do
        Menu(VRFW.commands.SET_LAYER_LOCAL_SCALE, L.CARD, card_scale, card_scale, 1, i)
      end
      UpdateMainMemberIcomFormationPos(o.formation, true)
      for _, p in ipairs(o.starters) do
        if p.position < cards then
          UpdateMemberCharaIconInfoByChrStHdl(p.handle, p.position, o.formation, 0, p.level, p.captain, L.CARD,
            p.position, nil, true, true, o.uniform)
          shown[p.position] = true
        end
      end
    end
    -- the bench cards are filled by the same INCLUDE call on their own instances, placed by the caller's column
    local bench = {}
    for k, p in ipairs(o.bench ~= nil and o.bench.members or {}) do
      if p.position < cards then
        UpdateMemberCharaIconInfoByChrStHdl(p.handle, p.position, o.formation, 0, p.level, p.captain, L.CARD,
          p.position, nil, true, true, o.uniform)
        bench[p.position] = k - 1
      end
    end
    -- the cards' places on the frame at its own size, from the lineup's centre
    local at = {}
    for i = 0, cards - 1 do
      if shown[i] then
        local cx, cy = Menu(VRFW.commands.LAYER_GLOBAL_POSITION, L.CARD, i)
        if type(cx) == "number" and type(cy) == "number" then
          at[i] = {cx - o.x, cy - o.y}
        end
      end
    end
    local x, y = o.x, o.y
    for i = 0, cards - 1 do
      if shown[i] then
        if at[i] ~= nil then
          PutRoot(L.CARD, i, x + at[i][1] * scale, y + at[i][2] * scale)
        end
        Menu(VRFW.commands.SET_LAYER_LOCAL_SCALE, L.CARD, scale * card_scale, scale * card_scale, 1, i)
        if o.priority ~= nil then
          Menu(VRFW.commands.SET_DRAW_PRIORITY, L.CARD, i, o.priority + 1, true)
        end
      end
      if bench[i] ~= nil then
        local b = o.bench
        Menu(VRFW.commands.SET_LAYER_LOCAL_SCALE, L.CARD, b.scale, b.scale, 1, i)
        PutRoot(L.CARD, i, b.x + bench[i] * (b.step_x or 0), b.y - bench[i] * (b.step or 0))
        if o.priority ~= nil then
          Menu(VRFW.commands.SET_DRAW_PRIORITY, L.CARD, i, o.priority + 1, true)
        end
      end
      VRFW.paint.show(L.CARD, i, shown[i] == true or bench[i] ~= nil)
    end
    Menu(VRFW.commands.SET_LAYER_LOCAL_SCALE, L.FRAME, scale, scale, 1, 0)
    PutRoot(L.FRAME, 0, x, y - middle * scale)
    ShowCoach(o)
    ShowFormationName(o, y - middle * scale, scale)
    return true
  end
end
