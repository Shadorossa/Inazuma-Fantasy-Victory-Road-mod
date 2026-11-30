-- A piece of the player page block (player_page.lua).
  local G = VictoryRoadDeluxe.player_page   -- the page table of the block this piece joins
  function G.empty()
    if not On() then
      return
    end
    local h = 0
    if type(GetPersonalPlateSelectCharaStHdlAuto) == "function" then
      local ok, v = pcall(GetPersonalPlateSelectCharaStHdlAuto)
      h = ok and type(v) == "number" and v or 0
    end
    local empty = h == 0
    if not empty and type(IsInvalidSoccerCharaHdl) == "function" then
      local ok, bad = pcall(IsInvalidSoccerCharaHdl, h)
      empty = ok and bad == true
    end
    if empty and not G.emptyHidden then
      G.emptyHidden = true
      for _, l in ipairs({G.PAGE, G.PLATE, G.STATUS, G.BAND, G.SLANT, G.TAG}) do
        if Exists(l) and Cmd(C.IS_OPEN, l, 0) == true then
          Cmd(C.VIS, l, 0, false)
        end
      end
      if type(G.bars_visible) == "function" then
        G.bars_visible(false)
      end
      pcall(G.mod_pages_hide)
      if type(SetVisiblePersonalPlateLayerAll) == "function" then
        pcall(SetVisiblePersonalPlateLayerAll, false)
      end
    elseif not empty and G.emptyHidden then
      G.emptyHidden = false
      for _, l in ipairs({G.PAGE, G.PLATE, G.STATUS}) do
        if Exists(l) and Cmd(C.IS_OPEN, l, 0) == true then
          Cmd(C.VIS, l, 0, true)
        end
      end
      if type(UpdatePersonalPlatePage) == "function" then
        pcall(UpdatePersonalPlatePage)
      end
    end
  end

  function G.equip_grid(L, mine)
    for k = 0, 4 do
      if Cmd(C.IS_OPEN, L, k) == true then
        if k <= 3 then
          local sc = mine and G.EQUIP_SCALE or 1
          Cmd(C.SCALE, L, sc, sc, 1, k)
        elseif mine then
          Cmd(C.VIS, L, k, false)
        end
      end
    end
  end

  function G.equip()
    if not Exists(G.EQUIP) then
      return
    end
    G.equip_grid(G.EQUIP, On() and G.ptype == 0)
  end
