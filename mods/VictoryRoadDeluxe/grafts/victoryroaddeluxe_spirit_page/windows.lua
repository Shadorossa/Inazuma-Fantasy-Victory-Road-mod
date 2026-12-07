-- A piece of the Spirit page block (spirit_page.lua): the fallback drawing when the card does not show, the game's own
-- aura window of the move's type (else its move window, else the empty window) moved to the page's attach rows.
  local S = VictoryRoadDeluxe.spirit_page
  local L, W = S.LAYOUT.layers, S.LAYOUT.windows
  local C = S.C

  -- Switches the windows' attach rows on the status base: the page's own rows (on), or the retail ones back (off). The
  -- rows are written only when the wanted set differs from the one this page wrote last (S.attached): the retail
  -- personal_plate_inc writes these rows only in OnSetupStatusBaseLayer, after which the page forgets what it wrote.
  function S.attach(on)
    if not S.exists(L.status) then
      return
    end
    local rpg = S.plate_type == S.LAYOUT.show.rpg_plate_type
    local want = on and "own" or (rpg and "retail_rpg" or "retail")
    if S.attached == want then
      return
    end
    S.attached = want
    local function Trace(row, active)
      VRFW.host.menu_command(@crc:CMND_SET_LAYER_ATTACH_LOCATOR_TRACE@, L.status, 0, row, active)
    end
    for _, a in ipairs(S.LAYOUT.attach) do
      local retail, retail_rpg, own = a.rows[1], a.rows[2], a.rows[3]
      if on then
        Trace(retail, false)
        Trace(retail_rpg, false)
        Trace(own, true)
      else
        Trace(own, false)
        Trace(retail, not a.by_plate or not rpg)
        Trace(retail_rpg, not a.by_plate or rpg)
      end
    end
  end

  -- Hides every window the fallback and the card use.
  function S.hide_windows()
    for _, window in ipairs(W.aura) do
      if S.exists(window) then
        VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, window, 0, false)
      end
    end
    for _, list in ipairs(W.chara_lists) do
      if S.exists(list) then
        VRFW.host.menu_command(C.LIST_VISIBLE, list, false)
      end
    end
    for _, layer in ipairs({L.detail, L.page_guide}) do
      if S.exists(layer) then
        VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, layer, 0, false)
      end
    end
    S.hide_instance(L.card, 0)
    S.hide_extras()                   -- both halves, the gauges and the badge
  end

  -- The move window's nodes the empty drawing hid, shown again (the retail fill does not).
  function S.reset_detail()
    local layer = L.detail
    if not S.detail_dirty or not S.exists(layer) then
      return
    end
    S.locator(layer, @crc:_pos_tension01@, true)
    S.locator(layer, @crc:_pos_at01@, true)
    VRFW.host.menu_command(VRFW.commands.PRIM_VISIBLE, layer, 0, S.PRIM_TENSION, true)
    VRFW.host.menu_command(VRFW.commands.PRIM_VISIBLE, layer, 0, S.PRIM_POWER, true)
    S.mesh(layer, @crc:_area_base01@, true)
    S.text_visible(layer, @crc:_text_area01@, true)
    S.mesh(layer, @crc:_icon_sp_area_dmy01@, true)
    S.mesh(layer, @crc:_icon_sp_area01_off@, false)
    S.mesh(layer, @crc:_item_win_line01@, true)
    S.detail_dirty = false
  end

  -- The game's aura window of `skill`'s type, on its first page; answers whether it shows.
  local function ShowAura(skill, chara)
    local t = VictoryRoadDeluxe.spirit_card.aura_type(skill)
    local window = t ~= nil and W.aura[t + 1] or nil
    if window == nil or not S.exists(window) or type(UpdateAuraSkillDetailInfo) ~= "function" then
      return false
    end
    S.open(window, 0)
    if not pcall(UpdateAuraSkillDetailInfo, skill, chara, nil, S.team_info(), 0)
        or VRFW.host.menu_command(@crc:CMND_IS_LAYER_VISIBLE@, window, 0) ~= true then
      return false
    end
    if S.exists(L.page_guide) then
      VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, L.page_guide, 0, false)
    end
    S.locator(window, @crc:_pos_list01@, false)
    S.locator(window, @crc:_pos_list02@, false)
    local name = S.move_name(skill, S.NAME_STYLE_AURA)
    if name ~= nil then
      VRFW.host.menu_command(@crc:CMND_SET_MENU_TEXT_STRING@, window, @crc:_text_fs01@, S.with_kind(name, skill), 0)
    end
    return true
  end

  -- The game's move window of `skill`; answers whether it shows.
  local function ShowDetail(skill, chara)
    if not S.exists(L.detail) or type(SetupPersonalPlateSkillDetailInfo) ~= "function" then
      return false
    end
    S.reset_detail()
    S.open(L.detail, 0)
    if not pcall(SetupPersonalPlateSkillDetailInfo, skill, chara, nil, S.team_info(), nil, true)
        or VRFW.host.menu_command(@crc:CMND_IS_LAYER_VISIBLE@, L.detail, 0) ~= true then
      return false
    end
    local name = S.move_name(skill)
    if name ~= nil then
      VRFW.host.menu_command(@crc:CMND_SET_MENU_TEXT_STRING@, L.detail, @crc:_text_name01@, S.with_kind(name, skill), 0)
    end
    return true
  end

  -- The game's move window drawn empty: the blank band and the empty card's name.
  local function ShowEmptyWindow()
    local layer = L.detail
    if not S.exists(layer) then
      return
    end
    S.open(layer, 0)
    S.detail_dirty = true
    VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, layer, 0, false)
    S.mesh(layer, @crc:_icon_sp_area01_off@, true)
    local atlas = S.LAYOUT.atlases.team02_02
    VRFW.host.menu_command(VRFW.commands.SET_SPRITE, layer, atlas, @crc:icon_sp_area05_off@, @crc:icon_sp_area01_off@, 0, 0)
    VRFW.host.menu_command(@crc:CMND_SET_MENU_TEXT_STRING@, layer, @crc:_text_area01@, "", 0)
    VRFW.host.menu_command(@crc:CMND_SET_MENU_TEXT_STRING@, layer, @crc:_text_name01@, S.text(S.LAYOUT.texts.empty_name), 0)
    VRFW.host.menu_command(@crc:CMND_SET_MENU_TEXT_STRING@, layer, @crc:_text_flavor01@, "", 0)
    VRFW.host.menu_command(VRFW.commands.SET_SPRITE, layer, atlas, @crc:sp_base_blank02@, @crc:sp_base01@, 0, 0)
    for _, mesh in ipairs({@crc:_icon_sp_area_dmy01@, @crc:_gtxt_longshoot01@, @crc:_icon_sp_sub_dmy01@, @crc:_area_base01@,
        @crc:_gtxt_cmd_at01@, @crc:_wlv_base01@, @crc:_ai_use01@, @crc:_item_win_line01@}) do
      S.mesh(layer, mesh, false)
    end
    S.locator(layer, @crc:_pos_tension01@, false)
    S.locator(layer, @crc:_pos_at01@, false)
    VRFW.host.menu_command(VRFW.commands.PRIM_VISIBLE, layer, 0, S.PRIM_TENSION, false)
    VRFW.host.menu_command(VRFW.commands.PRIM_VISIBLE, layer, 0, S.PRIM_POWER, false)
    S.text_visible(layer, @crc:_text_area01@, false)
    VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, layer, 0, true)
  end

  -- The fallback drawing of `skill` (0 = none) for card `chara`; answers how it drew.
  function S.show_fallback(skill, chara)
    S.hide_windows()
    if skill ~= 0 then
      if ShowAura(skill, chara) then
        return "aura window"
      end
      S.hide_windows()
      if ShowDetail(skill, chara) then
        return "move window"
      end
    end
    ShowEmptyWindow()
    return "empty window"
  end
