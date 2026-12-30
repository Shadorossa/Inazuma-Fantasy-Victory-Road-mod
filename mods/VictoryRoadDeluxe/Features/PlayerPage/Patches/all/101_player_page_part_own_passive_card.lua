-- lua_patch.scope: lazy

-- The player page piece «own_passive_card» (plate).
-- A lazy library: the player page block (Graft/victoryroaddeluxe_player_page/player_page.lua) calls the installer
-- where the piece ran before, so a menu loads only the pieces its block installs. No engine call at load.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
function VictoryRoadDeluxe.player_page_part_own_passive_card(E)
  local C, Log, On, Exists, Opened, Ready, Cmd = E.C, E.Log, E.On, E.Exists, E.Opened, E.Ready, E.Cmd
-- A player with an own passive (CMND_VRFW_OWN_PASSIVE) shows it as one card instead of the game's panel: his face on a
-- slanted card in the colour of his card frame with a blue rim, a band in the colour of his element with the element
-- icon and the passive's name, his team's crest at the band's right end, and the passive's icon on its tile before the
-- effect text (the icon of the series its player traits name, else its own or its element's, else the game's buff icon
-- of its effect). A stacking passive adds its value now in a small grey line under the text. A player without one keeps
-- the game's page. Layers and art: the OwnPassives folders (`<kind>/OwnPassives/`) (Features/OwnPassive/own_passive_card.toml,
-- Features/OwnPassive/Images/OwnPassiveCard); the numbers: player_page_layout.toml [plate.own_passive_card].
  local G = VictoryRoadDeluxe.player_page   -- the page table of the block this piece joins
  G.OPC = {
    WINDOW = VRFW.name_ids.victoryroaddeluxe_own_passive_card,
    FACE = VRFW.name_ids.victoryroaddeluxe_own_passive_card_face,
    VALUE = VRFW.name_ids.victoryroaddeluxe_own_passive_card_value,
    PANEL = VRFW.name_ids.team00_28_six_sense_detail_info,      -- the game's sixth sense panel, moved away while the card shows
    ATLAS = "#/menu/102_team/team11/victoryroaddeluxe_own_passive_card/victoryroaddeluxe_own_passive_card.g4tx",
    BAND_SPRITE = "victoryroaddeluxe_own_passive_card_band",    -- + the band number
    PLATE_SPRITE = "victoryroaddeluxe_own_passive_card_plate",  -- + the card frame NN
    RIM_SPRITE = VRFW.name_ids.victoryroaddeluxe_own_passive_card_rim,
    FACE_MASK = VRFW.name_ids.victoryroaddeluxe_own_passive_card_face_mask,
    FACE_CLEAR = VRFW.name_ids.victoryroaddeluxe_own_passive_card_clear,
    -- The window's meshes and their texture slots.
    BAND = VRFW.name_ids._orb_base01, BAND_SLOT = VRFW.name_ids.sixth_base01,
    PLATE = VRFW.name_ids._win_base01, PLATE_SLOT = VRFW.name_ids.sp_win_base01,
    RIM = VRFW.name_ids._icon_orb01_off, RIM_SLOT = VRFW.name_ids.icon_orb01_off,
    ELEMENT = VRFW.name_ids._passive_icon_build_dmy01, ELEMENT_SLOT = VRFW.name_ids.passive_icon_build_dmy01,
    CREST = VRFW.name_ids._icon_fs_area_dmy01, CREST_SLOT = VRFW.name_ids.icon_fs_area_dmy01,
    TILE = VRFW.name_ids._passive_sixth_base01, TILE_SLOT = VRFW.name_ids.passive_sixth_base01,
    TILE_ATLAS = "#/menu/102_team/team00/team00_26/team00_26.g4tx", TILE_SPRITE = VRFW.name_ids.passive_teambuff_base02,
    ICON = VRFW.name_ids._passive_teambuff_icon_dmy01, ICON_SLOT = VRFW.name_ids.passive_teambuff_icon_dmy01,
    NAME = VRFW.name_ids._text_name01, TEXT = VRFW.name_ids._text_flavor01,
    EMPTY_GROUP = VRFW.name_ids._pos_blank01, PASSIVE_GROUP = VRFW.name_ids._pos_passive01,
    HIDE = {VRFW.name_ids._icon_buff_dmy01, VRFW.name_ids._passive_icon_build_dmy02},
    -- The face layer's portrait slots: the mask the card's slant takes and the side tint it drops.
    FACE_MASK_SLOT = VRFW.name_ids.icon_chr_msk_l01, FACE_TINT_SLOT = VRFW.name_ids.icon_chr_color01_l01,
    VALUE_TEXT = VRFW.name_ids._text_bonus01, VALUE_OTHER = VRFW.name_ids._text_exp01,
    TEAMBUFF_ATLAS = "#/menu/200_icon/08_icon_teambuff/<LG>/icon_teambuff.g4tx",
    VALUE_ROWS = {percent = "VictoryRoadDeluxe.OwnPassiveCardValuePercent", flat = "VictoryRoadDeluxe.OwnPassiveCardValueFlat"},
    CHARA_INFO_ELEMENT = 13,    -- CMND_GET_CHARA_INFO field: the card's element (1 wind, 2 forest, 3 fire, 4 mountain)
    EFFECT_KIND = 2,            -- CMND_GET_PASSIVE_EFFECT_INFO field: the effect's buff icon type
    VS_SET = VRFW.commands.GET_VS_USE_TEAM_SET,   -- () -> the active team set
  }
  G.opc = G.opc or nil          -- the filled card: its player, face, crest and value line state
  G.opcShown, G.opcFaceShown, G.opcValueShown = G.opcShown or false, G.opcFaceShown or false, G.opcValueShown or false
  G.opcWindowShown = G.opcWindowShown or false   -- the window made visible since the card was last filled or hidden

  -- The card's numbers (player_page_layout.toml [plate.own_passive_card]); nil on a host without the card.
  local function Spec()
    return G.H.own_passive_card
  end

  -- Swaps sprite `sprite` of atlas `atlas` (a path or its crc) into texture slot `slot`; true when the atlas had it.
  local function Sprite(layer, atlas, sprite, slot, idx)
    if type(atlas) == "string" then
      atlas = VRFW.crc32(atlas)
    end
    return Cmd(VRFW.commands.SET_SPRITE, layer, atlas, sprite, slot, 0, idx) == true
  end

  local function Command(...)
    return VRFW.host.command(...)
  end

  -- The own passive page part (the OwnPassives folders (`<kind>/OwnPassives/`)) reads the passive's texts; nil while that part is off.
  local function OwnPage()
    local P = VictoryRoadDeluxe.own_passive_page
    return type(P) == "table" and type(P.own_passive) == "function" and P or nil
  end

  -- Player hdl's own passive as the card shows it: {passive, name, effect, effect_id}; nil for a player without one.
  function G.own_passive_card_display(hdl)
    local P = OwnPage()
    local passive = P ~= nil and P.own_passive(hdl) or 0
    if passive == 0 then
      return nil
    end
    local name, effect = P.split(P.description(passive))
    if name == nil then
      name = VRFW.host.text(P.SLOT_NAME)
    end
    return {passive = passive, name = name, effect = effect, effect_id = P.effect_id(passive)}
  end

  -- The game's team buff icon of the passive's effect: atlas, sprite; nil when it has none.
  local function BuffIcon(display)
    if type(GeTeamBuffIconTextureName) ~= "function" or display.effect_id == 0 then
      return nil
    end
    local has, kind = Command(VRFW.commands.GET_PASSIVE_EFFECT_INFO, display.effect_id, G.OPC.EFFECT_KIND, 0)
    if not has then
      return nil
    end
    local ok, sprite = pcall(GeTeamBuffIconTextureName, kind)
    if ok and sprite ~= nil and sprite ~= 0 then
      return G.OPC.TEAMBUFF_ATLAS, sprite
    end
    return nil
  end

  -- The passive's own icon (CMND_VRFW_PASSIVE_ICON: its element's or its own): atlas, sprite; nil when it has none.
  local function OwnIcon(display)
    local name = Command(VRFW.commands.VRFW_PASSIVE_ICON, display.passive)
    if type(name) ~= "string" or name == "" then
      return nil
    end
    local has, atlas, sprite = Command(VRFW.commands.VRFW_IMAGE_ICON, name)
    if has ~= true or type(atlas) ~= "number" or type(sprite) ~= "number" then
      return nil
    end
    return atlas, sprite
  end

  -- The icon of the series the passive's player traits name (CMND_VRFW_PASSIVE_SERIES): atlas, sprite; nil for none.
  local function SeriesIcon(display, hdl)
    local series = Command(VRFW.commands.VRFW_PASSIVE_SERIES, display.passive, hdl)
    if type(series) ~= "number" or series <= 0 then
      return nil
    end
    local has, sheet, sprite = Command(VRFW.commands.VRFW_SERIES_ICON, series, "on")
    if has ~= true or type(sheet) ~= "number" or type(sprite) ~= "number" then
      return nil
    end
    return sheet, sprite
  end

  -- The sources of the passive's icon in their order (display, hdl) -> atlas, sprite or nil: the series icon of its
  -- traits, its own icon, the game's buff icon of its effect (the level panel draws the same icon).
  G.OPC_ICON_SOURCES = {SeriesIcon, OwnIcon, BuffIcon}

  -- The passive's icon on its tile: the first of its icon sources; the next one while a sheet is not in.
  local function DrawIcon(L, display, hdl)
    local K = G.OPC
    Sprite(L, K.TILE_ATLAS, K.TILE_SPRITE, K.TILE_SLOT, 0)
    local drawn = false
    for _, source in ipairs(G.OPC_ICON_SOURCES) do
      local atlas, sprite = source(display, hdl)
      if atlas ~= nil and Sprite(L, atlas, sprite, K.ICON_SLOT, 0) then
        drawn = true
        break
      end
    end
    Cmd(C.MESH, L, K.TILE, drawn, 0)
    Cmd(C.MESH, L, K.ICON, drawn, 0)
  end

  -- The effect text as two balanced lines: one flow of words (CJK: characters) with the leading «<stat> <value>» kept
  -- on line 1, broken where the longer line is shortest; a colour tag open at the break is closed and reopened. Returns
  -- the text and the style crc to set (nil = the node's own).
  local function FitText(L, effect)
    local F = Spec().fit
    local literal = string.find(effect, "\\n", 1, true) ~= nil      -- the rows spell a line break as backslash + n
    local brk = literal and "\\n" or "\n"
    local lines, from = {}, 1
    while true do
      local at = string.find(effect, brk, from, true)
      local part = string.sub(effect, from, at and at - 1 or #effect)
      if part:match("%S") then
        lines[#lines + 1] = part
      end
      if at == nil then break end
      from = at + #brk
    end
    local toks, lead = {}, 0
    for li, line in ipairs(lines) do
      local cur, pos = nil, 1
      local sep = (li > 1 and not line:match("^[\224-\244]")) and " " or ""
      local function Flush()
        if cur ~= nil then
          toks[#toks + 1] = cur
          cur = nil
        end
      end
      while pos <= #line do
        local tag = line:match("^%[C%w*%]", pos)
        local b = line:byte(pos)
        if tag ~= nil then
          if cur == nil then cur, sep = {text = "", sep = sep}, "" end
          cur.text = cur.text .. tag
          pos = pos + #tag
        elseif b == 32 then
          Flush()
          sep = sep .. " "
          pos = pos + 1
        else
          local n = b >= 240 and 4 or b >= 224 and 3 or b >= 192 and 2 or 1
          local ch = line:sub(pos, pos + n - 1)
          if b >= 224 then                         -- CJK: a break may fall after every character
            if cur ~= nil and cur.text:gsub("%[C%w*%]", "") ~= "" then Flush() end
            if cur == nil then cur, sep = {text = "", sep = sep}, "" end
            cur.text = cur.text .. ch
            Flush()
          else
            if cur == nil then cur, sep = {text = "", sep = sep}, "" end
            cur.text = cur.text .. ch
          end
          pos = pos + n
        end
      end
      Flush()
      if li == 1 then lead = #lines > 1 and #toks or 1 end
    end
    if #toks < 2 then
      return effect, nil
    end
    local function Plain(t) return (t:gsub("%[C%w*%]", "")) end
    local function Units(t) return VRFW.text_fold.units(Plain(t)) end
    local function Build(k)
      local a, b, active = {}, {}, nil
      for i, t in ipairs(toks) do
        local dst = i <= k and a or b
        dst[#dst + 1] = (#dst > 0 and t.sep or "") .. t.text
        if i <= k then
          for tg in t.text:gmatch("%[C%w*%]") do active = tg ~= "[C]" and tg or nil end
        end
      end
      local l1, l2 = table.concat(a), table.concat(b)
      if active ~= nil then l1, l2 = l1 .. "[C]", active .. l2 end
      return l1, l2
    end
    local bestK, bestW = nil, nil
    for k = math.max(1, lead), #toks - 1 do
      local l1, l2 = Build(k)
      local w = math.max(Units(l1), Units(l2))
      if bestW == nil or w < bestW then bestK, bestW = k, w end
    end
    if bestK == nil then return effect, nil end
    local l1, l2 = Build(bestK)
    local function Wide(t)
      local m = VRFW.text_fold.measure(L, 0, G.OPC.TEXT, Plain(t))
      return m or Units(t) * F.unit_px
    end
    local widest = math.max(Wide(l1), Wide(l2))
    local style = nil
    local need = widest > 0 and F.width / widest or 1
    if need < F.min_squeeze then
      for _, size in ipairs(F.sizes) do
        style = VRFW.crc32(size.style)
        if need * F.base_size / size.px >= F.min_squeeze then break end
      end
    end
    return l1 .. brk .. l2, style
  end

  -- The handles on the pitch of the active team set as "hdl,hdl,…" ("" without an active set).
  local function Lineup()
    local K = G.OPC
    local set = Command(K.VS_SET)
    if type(set) ~= "number" or set < 0 then
      return ""
    end
    local out = {}
    for slot = 0, Spec().lineup_slots - 1 do
      local has, hdl = Command(VRFW.commands.TEAM_SET_MEMBER, set, 0, slot, 0)
      if has and type(hdl) == "number" and hdl ~= 0 then
        local hasp, position = Command(VRFW.commands.TEAM_SET_MEMBER, set, 0, slot, 1)
        if hasp and type(position) == "number" and position >= 0 and position <= Spec().last_starter then
          out[#out + 1] = string.format("%.0f", VRFW.ids.unsigned(hdl))
        end
      end
    end
    return table.concat(out, ",")
  end

  -- The grey value line of a stacking passive: its value now in the active team's line-up; nil when VRFW cannot know it
  -- here (a passive that stacks on events, no active team).
  local function ValueLine(hdl, passive)
    local lineup = Lineup()
    if lineup == "" then
      return nil
    end
    local known, value, unit = Command(VRFW.commands.VRFW_PASSIVE_CURRENT_VALUE, passive, hdl, lineup)
    local row = G.OPC.VALUE_ROWS[unit]
    if known ~= true or type(value) ~= "number" or row == nil then
      return nil
    end
    local text = VRFW.host.text(row)
    if text == "" then
      return nil
    end
    local number = value == math.floor(value) and string.format("%d", value) or string.format("%.1f", value)
    return Spec().value_colour .. VRFW.text_fold.fill_template(text, number) .. "[C]"
  end

  -- The paint ids of the crest on the window and of the portrait mask on the face layer.
  local OPC_CREST_PAINT = "VictoryRoadDeluxe.own_passive_card.crest"
  local OPC_MASK_PAINT = "VictoryRoadDeluxe.own_passive_card.mask"

  -- The crest paint of the window, never the bare quad (a white box): the quad held hidden; once the window's own
  -- textures are in, the slot back to the object's own texture (a retail fill's sprite outlives an emblem request) and
  -- emblem `crest` asked; once that is in too, the quad shown (VRFW.paint.loaded both times) and the card's wait for it over.
  local function CrestPaint(crest)
    return function(layer, inst)
      local K = G.OPC
      Cmd(C.MESH, layer, K.CREST, false, inst)
      VRFW.paint.loaded(layer, inst, OPC_CREST_PAINT, function(l, i)
        local S = Spec()
        Cmd(VRFW.commands.MODEL_SLOT_RESET, l, i, K.CREST_SLOT)
        Cmd(VRFW.commands.SET_ICON_TEXTURE, l, i, K.CREST, K.CREST_SLOT, crest, 0)
        Cmd(VRFW.commands.SET_PRIM_ALPHA, l, i, K.CREST, S.crest_alpha)
        VRFW.paint.loaded(l, i, OPC_CREST_PAINT, function(l2, i2)
          Cmd(C.MESH, l2, K.CREST, true, i2)
          G.opcCrest, G.opcCrestWait = crest, nil
        end)
      end)
    end
  end

  -- The mask paint of the face layer: the portrait cut to the card (the slanted mask in its mask slot and its side
  -- tint off) once the card's atlas is in.
  local function MaskPaint(layer, inst)
    local K = G.OPC
    if VRFW.paint.texture_in(K.ATLAS) and Sprite(layer, K.ATLAS, K.FACE_MASK, K.FACE_MASK_SLOT, inst) then
      Sprite(layer, K.ATLAS, K.FACE_CLEAR, K.FACE_TINT_SLOT, inst)
    end
  end

  -- The card's atlas came in: the face layer's mask is painted now when the layer is set up (else at its setup).
  local function MaskAtlasIn()
    local K = G.OPC
    if VRFW.paint.ready(K.FACE, 0) then
      MaskPaint(K.FACE, 0)
    end
  end

  -- Fills the card window L (instance 0, its local origin at the screen point origin) with player hdl's passive.
  local function Fill(L, hdl, display, origin)
    local K, S = G.OPC, Spec()
    local card = VRFW.player_badges.card_of(hdl) or 0
    -- The window's passive group on and its empty slot group off, as the game's own fill does.
    Cmd(VRFW.commands.NODE_VISIBLE, L, K.EMPTY_GROUP, false, 0)
    Cmd(VRFW.commands.TEXT_VISIBLE, L, K.EMPTY_GROUP, false, 0)
    Cmd(VRFW.commands.NODE_VISIBLE, L, K.PASSIVE_GROUP, true, 0)
    Cmd(VRFW.commands.TEXT_VISIBLE, L, K.PASSIVE_GROUP, true, 0)
    for _, m in ipairs(K.HIDE) do
      Cmd(C.MESH, L, m, false, 0)
    end
    Cmd(C.SET_TEXT, L, K.NAME, display.name, 0)
    -- The effect text's style first (one look for every card), then the fit measured in it.
    local base = VRFW.crc32(S.fit.style)
    Cmd(VRFW.commands.TEXT_STYLE, L, 0, K.TEXT, base)
    local fitted, style = display.effect, nil
    local ok, f1, f2 = pcall(FitText, L, display.effect)
    if ok and type(f1) == "string" then fitted, style = f1, f2 end
    Cmd(C.SET_TEXT, L, K.TEXT, fitted, 0)
    if style ~= nil and style ~= base then
      Cmd(VRFW.commands.TEXT_STYLE, L, 0, K.TEXT, style)
    end
    Cmd(C.TEXT_VIS, L, K.TEXT, true, 0)
    -- The band of his element (1 wind, 2 forest, 3 fire, 4 mountain; any other the neutral band).
    local okE, element = Command(VRFW.commands.GET_CHARA_INFO, card, K.CHARA_INFO_ELEMENT)
    element = (okE ~= false and type(element) == "number" and element >= 1 and element <= S.elements) and element or 0
    local atlas = K.ATLAS
    Cmd(C.MESH, L, K.BAND, Sprite(L, atlas, VRFW.crc32(K.BAND_SPRITE .. element), K.BAND_SLOT, 0), 0)
    -- The slanted card: the face of his card frame (the default frame when the atlas has none for it) and the rim.
    local frame = VRFW.card_style.card_frame(hdl) or S.default_frame
    local plate = Sprite(L, atlas, VRFW.crc32(string.format("%s%02d", K.PLATE_SPRITE, frame)), K.PLATE_SLOT, 0)
      or Sprite(L, atlas, VRFW.crc32(string.format("%s%02d", K.PLATE_SPRITE, S.default_frame)), K.PLATE_SLOT, 0)
    Cmd(C.MESH, L, K.PLATE, plate, 0)
    Cmd(C.MESH, L, K.RIM, Sprite(L, atlas, K.RIM_SPRITE, K.RIM_SLOT, 0), 0)
    local icon = card ~= 0 and VRFW.chara_icons.element(card) or nil
    Cmd(C.MESH, L, K.ELEMENT, icon ~= nil and Sprite(L, icon.tex, icon.sprite, K.ELEMENT_SLOT, 0), 0)
    DrawIcon(L, display, hdl)
    -- A levels passive: the level panel (101_player_page_part_own_passive_levels.lua) takes the place of the band, name, text and icon.
    local levels = G.own_passive_levels_read(hdl, display)
    G.own_passive_levels_window(L, levels ~= nil)
    -- The trait tab (101_player_page_part_own_passive_traits.lua) sits on the name band: none on a levels panel.
    local traits = levels == nil and G.own_passive_traits_read(hdl) or nil
    -- Another player: the previous face off until this card's face is drawn.
    local before = G.opc
    if G.opcFaceShown and (before == nil or before.card ~= card) and Opened(K.FACE, 0) == true then
      Cmd(C.VIS, K.FACE, 0, false)
      G.opcFaceShown = false
    end
    local crest = card ~= 0 and Command(VRFW.commands.VRFW_CARD_CREST, card) or 0
    crest = type(crest) == "number" and crest or 0
    -- The crest: a paint of the window instance (VRFW.paint), asked once on the set-up instance. The one it already shows
    -- stays (another player of the same team); a new one holds the card off the screen until it is in (CrestWaits).
    if crest ~= 0 and levels == nil then
      if G.opcCrest ~= crest then
        G.opcCrest, G.opcCrestWait = nil, S.crest_wait_frames
        VRFW.paint.on(L, 0, OPC_CREST_PAINT, CrestPaint(crest))
      end
    else
      G.opcCrest, G.opcCrestWait = nil, nil
      VRFW.paint.off(L, 0, OPC_CREST_PAINT)
      VRFW.paint.unload(L, 0, OPC_CREST_PAINT)
      Cmd(C.MESH, L, K.CREST, false, 0)
    end
    local x0, y0 = origin[1] + S.top_left[1], origin[2] - S.top_left[2]
    -- No value line in the players-universe mode (the album, an office candidate: not in the club's line-up).
    local value = nil
    if G.view_mode() ~= true then
      local okV, line = pcall(ValueLine, hdl, display.passive)
      value = okV and line or nil
    end
    G.opc = {card = card, face_x = x0 + S.face_at[1], face_y = y0 + S.face_at[2], drawn = false, face = false,
      masked = false, value = value, value_x = origin[1] + S.value_at[1], value_y = origin[2] - S.value_at[2],
      value_set = false, levels = levels, traits = traits, display = display, hdl = hdl}
    return true
  end

  -- True while the filled card waits for its crest: the whole card then comes up at once with it. A crest that never
  -- loads holds the card for the layout's `crest_wait_frames` at most. The layout pass runs on events, so a waiting card
  -- asks for the next frame's: without it the card stayed hidden, its page empty, until something else changed.
  local function CrestWaits()
    if G.opcCrestWait == nil then
      return false
    end
    G.opcCrestWait = G.opcCrestWait - 1
    if G.opcCrestWait <= 0 then
      G.opcCrestWait = nil
      return false
    end
    G.layout_due()
    return true
  end

  -- The value line on its own cell layer: shown only while the card's window is up and the passive has a value now;
  -- placed once per card at the line's centre, just over the window.
  local function ValueStep(w)
    local K, S = G.OPC, Spec()
    if not Exists(K.VALUE) then
      return
    end
    local up = w ~= nil and w.value ~= nil and G.opcShown
    if not up then
      if G.opcValueShown and Opened(K.VALUE, 0) == true then
        Cmd(C.VIS, K.VALUE, 0, false)
      end
      G.opcValueShown = false
      return
    end
    if not Ready(K.VALUE, 0) then
      return
    end
    if not w.value_set then
      w.value_set = true
      if not G.ready[K.VALUE * 16] then
        G.ready[K.VALUE * 16] = true
        Cmd(C.TRACE, G.PAGE, 0, K.VALUE, true)    -- in the page's frame, as the window
      end
      Cmd(C.SET_TEXT, K.VALUE, K.VALUE_TEXT, w.value, 0)
      Cmd(C.SET_TEXT, K.VALUE, K.VALUE_OTHER, "", 0)
      Cmd(C.POS, K.VALUE, w.value_x - S.value_cell_centre[1], -(w.value_y + S.value_cell_centre[2]), 0, 0)
      local priority = tonumber(Cmd(VRFW.commands.GET_DRAW_PRIORITY, K.WINDOW, 0))
      if priority ~= nil then
        Cmd(VRFW.commands.SET_DRAW_PRIORITY, K.VALUE, 0, priority + S.value_over_window, true)
      end
    end
    if not G.opcValueShown then
      Cmd(C.VIS, K.VALUE, 0, true)
      G.opcValueShown = true
    end
  end

  -- The face from the screen's frame: shown while the card shows, drawn once per filled card.
  local function FaceStep(w)
    local K, S = G.OPC, Spec()
    if not Exists(K.FACE) then
      return
    end
    if w == nil or not G.opcShown then
      if G.opcFaceShown and Opened(K.FACE, 0) == true then
        Cmd(C.VIS, K.FACE, 0, false)
      end
      G.opcFaceShown = false
      return
    end
    if not Ready(K.FACE, 0) then
      return
    end
    if not G.ready[K.FACE * 16] then
      G.ready[K.FACE * 16] = true
      Cmd(C.TRACE, G.PAGE, 0, K.FACE, true)       -- in the page's frame, as the page's other parts
      Cmd(VRFW.commands.SET_DRAW_PRIORITY, K.FACE, 0, G.opcFacePriority or S.min_priority + 1, true)
    end
    -- The portrait cut to the card: a paint of the face layer, painted once the card's atlas is in (VRFW.paint).
    if not w.masked then
      w.masked = true
      VRFW.paint.on(K.FACE, 0, OPC_MASK_PAINT, MaskPaint)
      VRFW.paint.texture(K.ATLAS, OPC_MASK_PAINT, MaskAtlasIn)
    end
    if not w.drawn then
      w.drawn = true
      w.face = VRFW.face_icon.card(K.FACE, 0, {card = w.card}, w.face_x, w.face_y, S.face_size) ~= false
    end
    if G.opcFaceShown ~= w.face then
      Cmd(C.VIS, K.FACE, 0, w.face)
      G.opcFaceShown = w.face
    end
  end

  -- The window and its face drawn just over the page: over its white card on every host, under any window opened
  -- over the page.
  local function Priority(L)
    local S = Spec()
    local page = tonumber(Cmd(VRFW.commands.GET_DRAW_PRIORITY, G.PAGE, 0))
    local priority = page ~= nil and math.max(S.min_priority, page + S.over_page) or S.min_priority
    Cmd(VRFW.commands.SET_DRAW_PRIORITY, L, 0, priority, true)
    G.opcFacePriority = priority + 1
  end

  -- Hides the card, its face and its value line, and gives the game's panel its place back.
  function G.own_passive_card_hide()
    local K = G.OPC
    if not G.opcShown then
      return
    end
    G.opcShown = false
    for _, l in ipairs({K.WINDOW, K.FACE, K.VALUE}) do
      if Exists(l) and Opened(l, 0) == true then
        Cmd(C.VIS, l, 0, false)
      end
    end
    G.opcFaceShown, G.opcValueShown, G.opcWindowShown = false, false, false
    G.own_passive_levels_hide()
    G.own_passive_traits_hide()
    if Exists(K.PANEL) and Opened(K.PANEL, 0) == true then
      Cmd(C.POS, K.PANEL, 0, 0, 0, 0)
    end
  end

  -- The plate's player changed: the card reads its player again.
  function G.own_passive_card_refresh()
    G.opcHdl = nil
    G.opcFilled = false
  end

  -- Runs on every layout pass and header refresh: the card while the sixth sense page shows a player with an own passive.
  function G.own_passive_card()
    local K, S = G.OPC, Spec()
    if S == nil then
      return
    end
    local L, waiting = K.WINDOW, false
    local page_up = On() and G.ptype == S.page_type and not G.in_office() and Exists(K.PANEL)
      and Opened(K.PANEL, 0) == true and Cmd(C.IS_VIS, K.PANEL, 0) == true
    if G.opcHdl ~= G.hdl then
      G.opcHdl = G.hdl
      G.opcDisplay = G.hdl ~= nil and G.own_passive_card_display(G.hdl) or nil
      G.opcFilled = false
    end
    if not page_up or G.opcDisplay == nil or not Exists(L) then
      G.own_passive_card_hide()
    else
      G.opcShown = true
      Cmd(C.POS, K.PANEL, 0, S.panel_off, 0, 0)
      if Ready(L, 0) then
        if not G.ready[L * 16] then
          G.ready[L * 16] = true
          Cmd(C.TRACE, G.PAGE, 0, L, true)
          Cmd(C.POS, L, S.origin[1], -S.origin[2], 0, 0)
          Priority(L)
          G.opcFilled = false
        end
        local refilled = false
        if not G.opcFilled then
          G.opcFilled = Fill(L, G.hdl, G.opcDisplay, S.origin)
          G.opcWindowShown, refilled = false, true
        end
        -- Shown again after every hide (another page, then back to this one), not only after a fill.
        waiting = G.opcFilled and CrestWaits()
        if waiting then
          Cmd(C.VIS, L, 0, false)
        elseif G.opcFilled and not G.opcWindowShown then
          Cmd(C.VIS, L, 0, true)
          G.opcWindowShown = true
          Log("PlayerPage own passive card window shown", refilled and "after a fill" or "again after a hide")
        end
      end
    end
    local w = not waiting and G.opc or nil   -- a card that waits for its crest shows none of its parts
    ValueStep(w)
    FaceStep(w)
    G.own_passive_levels_step(w)
    G.own_passive_traits_step(w)
  end

  -- Writes text piece t = {text, style, left, cy, w} into text cell instance i of layer L (a value line cell layer): its
  -- style, its box w wide with its left at t.left, centred on t.cy (screen px, y down); the layout's `text_cell` is the
  -- cell's box in its own units. Shared by the level panel, the trait tab and the zoom tag.
  function G.own_passive_text_cell(L, i, t)
    local K, cell = G.OPC, Spec().text_cell
    Cmd(VRFW.commands.TEXT_STYLE, L, i, K.VALUE_TEXT, VRFW.crc32(t.style))
    Cmd(C.NODE_SCALE, L, i, K.VALUE_TEXT, t.w, cell.height)
    Cmd(C.SET_TEXT, L, K.VALUE_TEXT, t.text, i)
    Cmd(C.SET_TEXT, L, K.VALUE_OTHER, "", i)
    G.own_passive_text_cell_place(L, i, t.left, t.cy)
  end
  -- Moves a written text cell: its box's left and centre line (screen px).
  function G.own_passive_text_cell_place(L, i, left, cy)
    local cell = Spec().text_cell
    Cmd(C.POS, L, left - cell.left, -(cy + cell.top - cell.height / 2), 0, i)
  end

  -- Hides instances from..count-1 of layer L.
  function G.own_passive_hide_from(L, from, count)
    for i = from, count - 1 do
      if Opened(L, i) == true then
        Cmd(C.VIS, L, i, false)
      end
    end
  end

  -- The instance count of a card layer (0 while it does not exist).
  function G.own_passive_layer_count(L)
    if not Exists(L) then
      return 0
    end
    return tonumber((Cmd(VRFW.commands.GET_CREATE_LAYER_NUM, L))) or 0
  end

  -- The card's layers, hidden with the block's own when the host menu closes.
  G.OPC_LAYERS = {G.OPC.WINDOW, G.OPC.FACE, G.OPC.VALUE}

  -- A setup of a card layer puts its defaults back: the card fills, draws and shows that layer again, and a card not
  -- up hides it again.
  G.on_screen_setup.own_passive_card = function(layer)
    local K, w = G.OPC, G.opc
    if layer == K.WINDOW then
      G.opcCrest = nil
      G.opcFilled, G.opcWindowShown, G.opcShown = false, false, true
    elseif layer == K.FACE then
      G.opcFaceShown = true
      if w ~= nil then
        w.drawn = false
      end
    elseif layer == K.VALUE then
      G.opcValueShown = true
      if w ~= nil then
        w.value_set = false
      end
    end
  end
end
