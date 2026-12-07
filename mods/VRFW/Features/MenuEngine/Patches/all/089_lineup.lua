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
    if layer ~= L.FRAME and layer ~= L.CARD then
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

  --- Advanced: Hides the frame and every card.
  function L.hide()
    VRFW.paint.show(L.FRAME, 0, false)
    for i = 0, Count(L.CARD) - 1 do
      VRFW.paint.show(L.CARD, i, false)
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

  -- The scale and centre that put the whole cards of `at` (places from the lineup's centre on the frame at its own size)
  -- inside box o.fit = {left, top, right, bottom} (layer space, y up): the cards' box centred on it, the scale no larger
  -- than `scale`. Places and card sizes shrink together, so cards apart at scale 1 stay apart. Unchanged when no card
  -- is placed or the card size is unknown.
  local function Fit(o, at, scale, card_scale)
    local x0, y0, x1, y1
    for i, p in pairs(at) do
      local w, h = VRFW.card_layout.card_size(L.CARD, i)
      if type(w) ~= "number" or type(h) ~= "number" then
        return scale, o.x, o.y
      end
      local hw, hh = w * card_scale / 2, h * card_scale / 2
      x0, x1 = math.min(x0 or math.huge, p[1] - hw), math.max(x1 or -math.huge, p[1] + hw)
      y0, y1 = math.min(y0 or math.huge, p[2] - hh), math.max(y1 or -math.huge, p[2] + hh)
    end
    if x0 == nil then
      return scale, o.x, o.y
    end
    local left, top, right, bottom = o.fit[1], o.fit[2], o.fit[3], o.fit[4]
    local s = math.min(scale, (right - left) / math.max(x1 - x0, 1), (top - bottom) / math.max(y1 - y0, 1))
    return s, (left + right) / 2 - s * (x0 + x1) / 2, (top + bottom) / 2 - s * (y0 + y1) / 2
  end

  --- Advanced: Draws a lineup with its centre at (x, y) (layer space, y up) at `scale`: o.formation, o.uniform and
  --- o.starters = { { handle, position, level, captain } } (an empty list draws the pitch alone); o.priority = the
  --- frame's draw priority over the screen's own plates (the cards one above), nil = the dock's; o.card_scale = the
  --- cards' size against the pitch's (nil = 1). The INCLUDE places the cards on the frame at its own size with the
  --- cards at o.card_scale (so a formation card spread, VRFW.card_layout.spread, solves them at that size); their
  --- places are then scaled round the centre with the frame, their sizes by scale x card_scale. o.fit = {left, top,
  --- right, bottom} (layer space, y up; optional): the box the cards must stay inside, whole cards counted; the lineup
  --- is then centred on the box and shrunk below `scale` when the formation would not fit (places and sizes together,
  --- so no card comes to overlap another). False when the screen lacks the layers, the frame's spots or the INCLUDE.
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
    if o.fit ~= nil then
      scale, x, y = Fit(o, at, scale, card_scale)
    end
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
      VRFW.paint.show(L.CARD, i, shown[i] == true)
    end
    Menu(VRFW.commands.SET_LAYER_LOCAL_SCALE, L.FRAME, scale, scale, 1, 0)
    PutRoot(L.FRAME, 0, x, y - middle * scale)
    return true
  end
end
