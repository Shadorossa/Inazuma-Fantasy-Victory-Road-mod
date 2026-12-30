-- lua_patch.scope: lazy

-- The player page piece «empty_equipment» (plate).
-- A lazy library: the player page block (Graft/victoryroaddeluxe_player_page/player_page.lua) calls the installer
-- where the piece ran before, so a menu loads only the pieces its block installs. No engine call at load.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
function VictoryRoadDeluxe.player_page_part_empty_equipment(E)
  local C, Log, On, Exists, Opened, Cmd = E.C, E.Log, E.On, E.Exists, E.Opened, E.Cmd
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
        if Exists(l) and Opened(l, 0) == true then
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
        if Exists(l) and Opened(l, 0) == true then
          Cmd(C.VIS, l, 0, true)
        end
      end
      if type(UpdatePersonalPlatePage) == "function" then
        pcall(UpdatePersonalPlatePage)
      end
    end
  end

  -- The screen that shows the plate hid it (an empty cell of the team dock: its SetVisiblePersonalPlateLayerAll(false)
  -- runs in the screen's script, so this script hears it only as VictoryRoadDeluxe.PLATE_SUBJECT_EVENT): the plate
  -- keeps no player then, so every piece this block draws on its own layers goes too (the band, the header slant, the
  -- tags, the bars, the page and sub-page dots, the team passive strips, the own passive card, the form badge, the mod
  -- pages). The pieces stay off until the screen shows a player again (G.host_subject).
  function G.subject_off()
    G.host_hide()
    G.type_tag_hide()
    G.zoom_tag_reset()
    G.fb_hide()
    pcall(G.mod_pages_hide)
    G.own_passive_card_hide()
    if Exists(G.DOTS) then
      local spec = G.H.passives
      for k = 0, 1 + #(spec ~= nil and spec.dot_x or {}) do
        if Opened(G.DOTS, k) == true then
          Cmd(C.VIS, G.DOTS, k, false)
        end
      end
    end
    if G.PR ~= nil and Exists(G.PR) and G.H.passives ~= nil then
      for i = 0, G.passive_row_count() - 1 do
        if Opened(G.PR, i) == true then
          Cmd(C.VIS, G.PR, i, false)
        end
      end
    end
  end

  -- The screen's news of the plate's player (VictoryRoadDeluxe.PLATE_SUBJECT_EVENT): false = it hid the plate (no
  -- player), true = it shows a player on it again (the pieces are filled again for him by the next layout pass).
  function G.host_subject(shown)
    local hid = shown ~= true
    if hid == G.hostHid then
      return
    end
    G.hostHid = hid
    G.layoutDue, G.dueBy = true, "plate subject"
    if hid then
      G.try("subject_off")
    else
      G.try("own_passive_card_refresh")
      G.try("passive_refresh")
    end
    Log("PlayerPage subject", hid and "none: the screen hid the plate" or "back")
  end

  function G.equip_grid(L, mine)
    for k = 0, 4 do
      if Opened(L, k) == true then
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
end
