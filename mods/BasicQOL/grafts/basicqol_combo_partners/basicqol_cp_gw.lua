do
  BasicQOL = BasicQOL or {}
  BasicQOL.combo_partner_card = BasicQOL.combo_partner_card or {}
  BasicQOL.combo_partner_card.LAYER = @crc:basicqol_cp_card@
  BasicQOL.combo_partner_card.KEY_N = @crc:basicqol_cp_gw_n@
  BasicQOL.combo_partner_card.KEY_H = {@crc:basicqol_cp_gw_h1@, @crc:basicqol_cp_gw_h2@, @crc:basicqol_cp_gw_h3@, @crc:basicqol_cp_gw_h4@}
  BasicQOL.combo_partner_card.KEY_I = {@crc:basicqol_cp_gw_i1@, @crc:basicqol_cp_gw_i2@, @crc:basicqol_cp_gw_i3@, @crc:basicqol_cp_gw_i4@}
  BasicQOL.combo_partner_card.N = 4
  BasicQOL.combo_partner_card.PRIO = {CARD = 885, BUTTON = 890}
  BasicQOL.combo_partner_card.WINDOW = @crc:general_win@ -- general_win (the window layer of type 191)
  BasicQOL.combo_partner_card.RETAIL_CARD = @crc:team00_01_chara_card_for_soccer@ -- team00_01_chara_card_for_soccer (general_window's own card)
  BasicQOL.combo_partner_card.CARD_ABOVE_CENTRE = 101 -- the retail card's joint (_pos_attach_chr01) above the window centre
  BasicQOL.combo_partner_card.DESIGN_CENTRE = {960, 540}
  BasicQOL.combo_partner_card.CARD_DY = -188
  BasicQOL.combo_partner_card.CARD_SPACING = 24
  -- card scale and height by the number of cards shown (the retail card size)
  BasicQOL.combo_partner_card.FIT = {[1] = {1.04, 212}, [2] = {1.04, 212}, [3] = {0.92, 212}, [4] = {0.8, 212}}
  BasicQOL.combo_partner_card.YN = {LAYER = @crc:general_win_yn_btn@, CURSOR = @crc:general_win_btn_cursor@,
    TEXT = @crc:_text_cmd_btn01@, DX = 300, DY = 150, PROBE_AT = {30, 36, 42, 90}}
  BasicQOL.combo_partner_card.BAND = {LAYER = @crc:general_win@, ANIM = 0.6875, BOTTOM = 150, TOP = 320, SHADOW_TOP = 376, SHADOW_MARGIN = 56,
    WIDTH = 2640, HEIGHT = 640, SHADOW_HEIGHT = 752, LINE_X = -1320, LINE_Y = 20,
    BASE = @crc:_win_base01@, SHADOW = @crc:_win_base_shadow01@, LINE_DOWN = @crc:_win_base_line01_d@,
    NODE_SCALE = 2885415772, NODE_TRANSLATION = 1856671416}
  BasicQOL.combo_partner_card.SHOW_AFTER = 24
  BasicQOL.combo_partner_card.OFF = {-4000, 4000}
  BasicQOL.combo_partner_card.C = {EXISTS = @crc:CMND_IS_EXIST_LAYER@, OPEN = @crc:CMND_OPEN_LAYER@, CLOSE_ARRAY = @crc:CMND_CLOSE_LAYER_ARRAY@, VIS = @crc:CMND_SET_LAYER_VISIBLE@, POS = @crc:CMND_SET_LAYER_LOCAL_POS@,
    SCALE = @crc:CMND_SET_LAYER_LOCAL_SCALE@, PRIO = @crc:CMND_SET_DRAW_PRIORITY@, TEXT_PRIO = @crc:CMND_SET_MENU_TEXT_PRIORITY@, IS_OPEN = @crc:CMND_IS_OPEN_LAYER@, GPOS = @crc:CMND_GET_LAYER_GLOBAL_POS@}
  BasicQOL.combo_partner_card.FACE_SLOT = @crc:icon_chr_dmy_l01@
  BasicQOL.combo_partner_card.ICON_MESHES = {@crc:_icon_chr_type_dmy_l01@, @crc:_icon_base_l01@,
    @crc:_icon_chr_position_dmy_l01@}
  BasicQOL.combo_partner_card.GREY = {@crc:gray_out@, 0.55}
  -- unnamed menu commands: a card by a player's handle, a card's look mode, a face icon reset, a sprite into a texture
  -- slot, a material colour
  BasicQOL.combo_partner_card.CMD = {CARD_BY_HANDLE = 3837561292, CARD_MODE = 2692063727, RESET_FACE = 4176779611,
    SET_SPRITE = 558735651, MATERIAL_COLOUR = 801406373}
  -- the unknown-partner sprite in #/menu/200_icon/15_icon_common/icon_common.g4tx
  BasicQOL.combo_partner_card.UNKNOWN = {tex = 2320109963,
    spr = @crc:basicqol_cp_unknown@}

  function BasicQOL.combo_partner_card.log(...)
    BasicQOL.combo_partner_card.logger = BasicQOL.combo_partner_card.logger or VRFW.logger.new("BasicQOL combo_partners gw")
    BasicQOL.combo_partner_card.logger(...)
  end

  function BasicQOL.combo_partner_card.reset()
    BasicQOL.combo_partner_card.cards = nil
    BasicQOL.combo_partner_card.opened, BasicQOL.combo_partner_card.filled, BasicQOL.combo_partner_card.logged = {}, {}, {}
    BasicQOL.combo_partner_card.shown, BasicQOL.combo_partner_card.frames = false, 0
    BasicQOL.combo_partner_card.anchor, BasicQOL.combo_partner_card.anchor_tries = nil, 0
    BasicQOL.combo_partner_card.fix, BasicQOL.combo_partner_card.fixes = {}, {}
  end
  if BasicQOL.combo_partner_card.opened == nil then
    BasicQOL.combo_partner_card.reset()
  end

  function BasicQOL.combo_partner_card.take(key)
    if not VRFW.param.has(key) then
      return nil
    end
    local v = tonumber(VRFW.param.get(key))
    VRFW.param.clear(key)
    return v
  end

  function BasicQOL.combo_partner_card.read()
    local m = BasicQOL.combo_partner_card.take(BasicQOL.combo_partner_card.KEY_N)
    local out = {}
    for i = 1, BasicQOL.combo_partner_card.N do
      local h = BasicQOL.combo_partner_card.take(BasicQOL.combo_partner_card.KEY_H[i]) or 0
      BasicQOL.combo_partner_card.take(BasicQOL.combo_partner_card.KEY_I[i])
      if m ~= nil and i <= m then
        out[#out + 1] = {hdl = VRFW.ids.unsigned(h)}
      end
    end
    if m == nil or #out == 0 then
      return nil
    end
    return out
  end

  function BasicQOL.combo_partner_card.any_handle()
    for _, c in ipairs(BasicQOL.combo_partner_card.cards or {}) do
      if c.hdl ~= 0 then
        return c.hdl
      end
    end
    return 0
  end

  function BasicQOL.combo_partner_card.fill(i, c)
    local L = BasicQOL.combo_partner_card.LAYER
    local random = c.hdl == 0
    local h = random and BasicQOL.combo_partner_card.any_handle() or c.hdl
    if h == 0 then
      return false, "no handle"
    end
    VRFW.formation_card_extra = VRFW.formation_card_extra or {}
    VRFW.formation_card_extra[L] = true
    local err = VRFW.host.menu_command(BasicQOL.combo_partner_card.CMD.CARD_BY_HANDLE, L, i, h, true, false, 0, 0, 0,
      false, false, 0, 0, false, false, 0, false, false, false, false, false, 1)
    if err == nil then
      return false, tostring(err)
    end
    if type(NotVisibleCharaCardInfo) == "function" then
      pcall(NotVisibleCharaCardInfo, L, i)
    end
    for _, m in ipairs({@crc:ega1400a_1@, @crc:ega1400a_2@, @crc:ega1450a_1@}) do
      VRFW.host.menu_command(BasicQOL.combo_partner_card.CMD.CARD_MODE, L, i, m, 3)
    end
    VRFW.host.menu_command(@crc:CMND_SET_MENU_COLLISION_HIT_ALL@ --[[collision]], L, i, false)
    if random then
      VRFW.host.menu_command(BasicQOL.combo_partner_card.CMD.RESET_FACE, L, i, BasicQOL.combo_partner_card.FACE_SLOT)
      VRFW.host.menu_command(BasicQOL.combo_partner_card.CMD.SET_SPRITE, L, BasicQOL.combo_partner_card.UNKNOWN.tex, BasicQOL.combo_partner_card.UNKNOWN.spr,
        BasicQOL.combo_partner_card.FACE_SLOT, 0, i)
      for _, m in ipairs(BasicQOL.combo_partner_card.ICON_MESHES) do
        VRFW.host.menu_command(@crc:CMND_SET_MESH_VISIBLE@, L, m, false, i)
      end
      local g = BasicQOL.combo_partner_card.GREY
      VRFW.host.menu_command(BasicQOL.combo_partner_card.CMD.MATERIAL_COLOUR, L, i, g[1], g[2], g[2], g[2])
    end
    return true, random and "random" or "player"
  end

  -- Hides an instance that is not drawn.
  function BasicQOL.combo_partner_card.park(L, i)
    VRFW.host.menu_command(BasicQOL.combo_partner_card.C.VIS, L, i, false)
    VRFW.host.menu_command(BasicQOL.combo_partner_card.C.POS, L, BasicQOL.combo_partner_card.OFF[1], BasicQOL.combo_partner_card.OFF[2], 0, i)
  end

  -- Returns the window centre (screen pixels, y down).
  function BasicQOL.combo_partner_card.centre()
    local a = BasicQOL.combo_partner_card.anchor or BasicQOL.combo_partner_card.DESIGN_CENTRE
    return a[1], a[2]
  end

  function BasicQOL.combo_partner_card.find_anchor()
    local C = BasicQOL.combo_partner_card.C
    local open = funcLuaMenuCommand(C.IS_OPEN, BasicQOL.combo_partner_card.RETAIL_CARD, 0) == true
    if open then
      VRFW.host.menu_command(C.VIS, BasicQOL.combo_partner_card.RETAIL_CARD, 0, false)
    end
    if BasicQOL.combo_partner_card.anchor ~= nil or not open or BasicQOL.combo_partner_card.anchor_tries > 60 then
      return false
    end
    BasicQOL.combo_partner_card.anchor_tries = BasicQOL.combo_partner_card.anchor_tries + 1
    local gx, gy = VRFW.host.menu_command(C.GPOS, BasicQOL.combo_partner_card.RETAIL_CARD, 0)
    if gx == nil or type(gx) ~= "number" or type(gy) ~= "number" then
      return false
    end
    local x, y = gx, -gy + BasicQOL.combo_partner_card.CARD_ABOVE_CENTRE
    if x < 400 or x > 1520 or y < 200 or y > 900 then
      if BasicQOL.combo_partner_card.anchor_tries == 1 or BasicQOL.combo_partner_card.anchor_tries == 60 then
        BasicQOL.combo_partner_card.log("anchor not plausible", math.floor(x + 0.5), math.floor(y + 0.5), "try", BasicQOL.combo_partner_card.anchor_tries)
      end
      return false
    end
    BasicQOL.combo_partner_card.anchor = {x, y}
    BasicQOL.combo_partner_card.log("anchor", "window centre", math.floor(x + 0.5), math.floor(y + 0.5))
    return true
  end

  function BasicQOL.combo_partner_card.draw(i)
    local cards = BasicQOL.combo_partner_card.cards
    local c = cards ~= nil and cards[i + 1] or nil
    local L = BasicQOL.combo_partner_card.LAYER
    if c == nil or i >= BasicQOL.combo_partner_card.N then
      BasicQOL.combo_partner_card.park(L, i)
      return
    end
    local C = BasicQOL.combo_partner_card.C
    local m = math.min(#cards, BasicQOL.combo_partner_card.N)
    local fits = BasicQOL.combo_partner_card.FIT
    local fit = fits[m] or fits[1]
    local step = fit[2] * fit[1] + BasicQOL.combo_partner_card.CARD_SPACING
    local cx, cy = BasicQOL.combo_partner_card.centre()
    local x, y = cx + (i - (m - 1) / 2) * step, cy + BasicQOL.combo_partner_card.CARD_DY
    if BasicQOL.combo_partner_card.filled[i] == nil then
      local okf, filled, what = pcall(BasicQOL.combo_partner_card.fill, i, c)
      BasicQOL.combo_partner_card.filled[i] = {ok = okf and filled == true, what = tostring(what)}
    end
    local f = BasicQOL.combo_partner_card.filled[i]
    VRFW.host.menu_command(C.POS, L, x, -y, 0, i)
    VRFW.host.menu_command(C.SCALE, L, fit[1], fit[1], 1, i)
    VRFW.host.menu_command(C.PRIO, L, i, BasicQOL.combo_partner_card.PRIO.CARD, true)
    VRFW.host.menu_command(C.VIS, L, i, f.ok and BasicQOL.combo_partner_card.shown)
    if BasicQOL.combo_partner_card.shown and not BasicQOL.combo_partner_card.logged[i] then
      BasicQOL.combo_partner_card.logged[i] = true
      BasicQOL.combo_partner_card.log("card drawn", i, string.format("%08X", c.hdl), "of", m, "fill", tostring(f.ok), f.what, "at",
        math.floor(x + 0.5), math.floor(y + 0.5), "scale", fit[1])
    end
  end

  function BasicQOL.combo_partner_card.draw_all()
    for i = 0, BasicQOL.combo_partner_card.N - 1 do
      if BasicQOL.combo_partner_card.opened[i] then
        BasicQOL.combo_partner_card.draw(i)
      end
    end
  end

  function BasicQOL.combo_partner_card.settle(L, i, tx, ty)
    local gx, gy = VRFW.host.menu_command(BasicQOL.combo_partner_card.C.GPOS, L, i)
    if gx == nil or type(gx) ~= "number" or type(gy) ~= "number" then
      return false
    end
    local key = L .. ":" .. i
    local fix = BasicQOL.combo_partner_card.fix[key] or {0, 0}
    local dx, dy = tx - gx, ty + gy
    if math.abs(dx) <= 4 and math.abs(dy) <= 4 then
      return true
    end
    BasicQOL.combo_partner_card.fixes[key] = (BasicQOL.combo_partner_card.fixes[key] or 0) + 1
    if BasicQOL.combo_partner_card.fixes[key] > 2 then
      return false
    end
    BasicQOL.combo_partner_card.fix[key] = {fix[1] + dx, fix[2] + dy}
    return false
  end

  function BasicQOL.combo_partner_card.buttons()
    local B, C = BasicQOL.combo_partner_card.YN, BasicQOL.combo_partner_card.C
    local wx, wy = BasicQOL.combo_partner_card.centre()
    pcall(BasicQOL.combo_partner_card.cut_band, true)
    for i = 0, 1 do
      if funcLuaMenuCommand(C.IS_OPEN, B.LAYER, i) == true then
        VRFW.host.menu_command(C.PRIO, B.LAYER, i, BasicQOL.combo_partner_card.PRIO.BUTTON, true)
        VRFW.host.menu_command(C.TEXT_PRIO, B.LAYER, i, B.TEXT, BasicQOL.combo_partner_card.PRIO.BUTTON + 1)
        VRFW.host.menu_command(C.VIS, B.LAYER, i, true)
        local tx, ty = wx + (i == 0 and -B.DX or B.DX), wy + B.DY
        if not BasicQOL.combo_partner_card.settle(B.LAYER, i, tx, ty) then
          local fix = BasicQOL.combo_partner_card.fix[B.LAYER .. ":" .. i]
          if fix ~= nil then
            VRFW.host.menu_command(C.POS, B.LAYER, fix[1], -fix[2], 0, i)
          end
        end
      end
    end
    if funcLuaMenuCommand(C.IS_OPEN, B.CURSOR, 0) == true then
      VRFW.host.menu_command(C.PRIO, B.CURSOR, 0, BasicQOL.combo_partner_card.PRIO.BUTTON + 2, true)
    end
  end

  -- the band cut to B.BOTTOM (cut = true) or back to the retail size (cut = false)
  function BasicQOL.combo_partner_card.cut_band(cut)
    local B = BasicQOL.combo_partner_card.BAND
    local below = cut and B.BOTTOM / B.ANIM or B.TOP
    local top_edge_shift = cut and (B.TOP * B.ANIM - B.BOTTOM) or 0 -- drawn px the lower edge line moves up
    VRFW.host.menu_command(B.NODE_SCALE, B.LAYER, 0, B.BASE, B.WIDTH, B.TOP + below)
    VRFW.host.menu_command(B.NODE_SCALE, B.LAYER, 0, B.SHADOW, B.WIDTH, B.SHADOW_TOP + below + B.SHADOW_MARGIN)
    VRFW.host.menu_command(B.NODE_TRANSLATION, B.LAYER, 0, B.LINE_DOWN, B.LINE_X, B.LINE_Y + top_edge_shift, 0)
    BasicQOL.combo_partner_card.band_cut = cut
  end

  -- Wraps the type 190 and 191 setup.
  VRFW.host.wrap_once("setupChangeAvatarRarity", "BasicQOL.combo_partner_card", function(prev, ...)
    BasicQOL.combo_partner_card.reset()
    local ok, cards = pcall(BasicQOL.combo_partner_card.read)
    if ok and cards ~= nil then
      local exists = VRFW.host.menu_command(BasicQOL.combo_partner_card.C.EXISTS, BasicQOL.combo_partner_card.LAYER)
      if exists == true then
        BasicQOL.combo_partner_card.cards = cards
        -- Opens only the instances that have a card.
        for i = 0, math.min(#cards, BasicQOL.combo_partner_card.N) - 1 do
          if type(NameSetting_CharaCard) == "function" then
            pcall(NameSetting_CharaCard, BasicQOL.combo_partner_card.LAYER, i)
          end
          VRFW.host.menu_command(BasicQOL.combo_partner_card.C.OPEN, BasicQOL.combo_partner_card.LAYER, i)
        end
        BasicQOL.combo_partner_card.log("card window", #cards, "cards: layer opening")
      else
        BasicQOL.combo_partner_card.log("card window", #cards, "cards: layer basicqol_cp_card missing in general_window (menu data)")
      end
    elseif not ok then
      BasicQOL.combo_partner_card.log("card window read failed", tostring(cards))
    end
    return prev(...)
  end)

  VRFW.host.wrap_once("OnSetupLayer", "BasicQOL.combo_partner_card", function(prev, a1, a2, ...)
    local r = table.pack(prev(a1, a2, ...))
    if a1 == BasicQOL.combo_partner_card.LAYER then
      BasicQOL.combo_partner_card.park(a1, a2 or 0)
    end
    return table.unpack(r, 1, r.n)
  end)

  VRFW.host.wrap_once("OnOpenLayer", "BasicQOL.combo_partner_card", function(prev, a1, a2, ...)
    local r = table.pack(prev(a1, a2, ...))
    if a1 == BasicQOL.combo_partner_card.LAYER then
      BasicQOL.combo_partner_card.park(a1, a2 or 0)
      if BasicQOL.combo_partner_card.cards ~= nil then
        BasicQOL.combo_partner_card.opened[a2 or 0] = true
        local ok, err = pcall(BasicQOL.combo_partner_card.draw, a2 or 0)
        if not ok then
          BasicQOL.combo_partner_card.log("card draw failed", tostring(err))
        end
      end
    elseif a1 == BasicQOL.combo_partner_card.RETAIL_CARD and BasicQOL.combo_partner_card.cards ~= nil then
      VRFW.host.menu_command(BasicQOL.combo_partner_card.C.VIS, a1, a2 or 0, false)
    end
    return table.unpack(r, 1, r.n)
  end)

  -- the cards show when the window's open animation has ended (the band is up), as the retail card does
  VRFW.host.wrap_once("OnOpenEndLayer", "BasicQOL.combo_partner_card", function(prev, a1, a2, ...)
    local r = table.pack(prev(a1, a2, ...))
    if a1 == BasicQOL.combo_partner_card.WINDOW and BasicQOL.combo_partner_card.cards ~= nil and not BasicQOL.combo_partner_card.shown then
      BasicQOL.combo_partner_card.shown = true
      pcall(BasicQOL.combo_partner_card.find_anchor)
      pcall(BasicQOL.combo_partner_card.draw_all)
    end
    return table.unpack(r, 1, r.n)
  end)

  -- frame-calls: loop left: while the confirm popup holds partner cards, IS_OPEN_LAYER of the retail card each Step and
  -- its hide again (the show after the window opens is not identified); cards are drawn only on a new anchor or show.
  VRFW.host.wrap_once("Step", "BasicQOL.combo_partner_card", function(prev, ...)
    local r = table.pack(prev(...))
    if BasicQOL.combo_partner_card.cards ~= nil then
      BasicQOL.combo_partner_card.frames = BasicQOL.combo_partner_card.frames + 1
      local okA, measured = pcall(BasicQOL.combo_partner_card.find_anchor)
      local redraw = okA and measured == true
      if not BasicQOL.combo_partner_card.shown and BasicQOL.combo_partner_card.frames >= BasicQOL.combo_partner_card.SHOW_AFTER then
        BasicQOL.combo_partner_card.shown = true
        redraw = true
      end
      if redraw then
        pcall(BasicQOL.combo_partner_card.draw_all)
      end
      for _, at in ipairs(BasicQOL.combo_partner_card.YN.PROBE_AT) do
        if BasicQOL.combo_partner_card.shown and BasicQOL.combo_partner_card.frames == at then
          local okb, err = pcall(BasicQOL.combo_partner_card.buttons)
          if not okb then
            BasicQOL.combo_partner_card.log("buttons failed", tostring(err))
          end
        end
      end
    end
    return table.unpack(r, 1, r.n)
  end)

  VRFW.host.wrap_once("CloseBasaraShopLayer", "BasicQOL.combo_partner_card", function(prev, ...)
    if BasicQOL.combo_partner_card.cards ~= nil then
      VRFW.host.menu_command(BasicQOL.combo_partner_card.C.CLOSE_ARRAY, BasicQOL.combo_partner_card.LAYER)
      if BasicQOL.combo_partner_card.band_cut then
        pcall(BasicQOL.combo_partner_card.cut_band, false)
      end
      BasicQOL.combo_partner_card.reset()
    end
    return prev(...)
  end)
end
