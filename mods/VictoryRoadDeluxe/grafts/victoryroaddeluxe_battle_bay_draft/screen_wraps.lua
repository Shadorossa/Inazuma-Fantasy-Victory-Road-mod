-- The Draft screen's wrappers of the retail grid functions (setup, open, decide, back, formation and tactics panels).
--@lib vrfw_block_helpers.lua#Wrap
do
  Wrap("VictoryRoadDeluxe.battle_bay_draft_screen_wraps", "Step", { around = function(step, ...)
    local r = table.pack(step(...))
    VictoryRoadDeluxe.battle_bay_draft_step()
    return table.unpack(r, 1, r.n)
  end })

  -- Sets up the Draft cards.
  Wrap("VictoryRoadDeluxe.battle_bay_draft_screen_wraps", "OnSetupLayer", { around = function(setup, a1, a2, ...)
    if a1 == VictoryRoadDeluxe.battle_bay_draft.SLOT or a1 == VictoryRoadDeluxe.battle_bay_draft.CARD then
      pcall(VictoryRoadDeluxe.battle_bay_draft_card_layers)
    end
    local r = table.pack(setup(a1, a2, ...))
    if a1 == VictoryRoadDeluxe.battle_bay_draft.SLOT or a1 == VictoryRoadDeluxe.battle_bay_draft.CARD then
      local ok, err = pcall(function()
        VictoryRoadDeluxe.battle_bay_draft_name(a1, a2)
        VictoryRoadDeluxe.battle_bay_draft_cursor_labels_off(a1, a2)
        funcLuaMenuCommand(@crc:CMND_SET_DRAW_PRIORITY@, a1, a2, VictoryRoadDeluxe.battle_bay_draft.PRIO, true)
      end)
      if not ok then
        VictoryRoadDeluxe.battle_bay_draft_log("card setup error", tostring(err))
      end
    elseif a1 == VictoryRoadDeluxe.battle_bay_draft.ANCHOR then
      VictoryRoadDeluxe.battle_bay_draft_anchor_park(a2)
    elseif a1 == VictoryRoadDeluxe.battle_bay_draft_pack.QUAD or a1 == VictoryRoadDeluxe.battle_bay_draft_pack.TXT or a1 == VictoryRoadDeluxe.battle_bay_draft_pack.CREST then
      pcall(VictoryRoadDeluxe.battle_bay_draft_pack_priority, a1, a2)
    elseif a1 == VictoryRoadDeluxe.battle_bay_draft_formation.QUAD or a1 == VictoryRoadDeluxe.battle_bay_draft_formation.TXT then
      pcall(VictoryRoadDeluxe.battle_bay_draft_formation_priority, a1, a2)
    elseif VictoryRoadDeluxe.battle_bay_draft_side_layer(a1) then
      pcall(VictoryRoadDeluxe.battle_bay_draft_side_setup, a1, a2)
    end
    return table.unpack(r, 1, r.n)
  end })

  Wrap("VictoryRoadDeluxe.battle_bay_draft_screen_wraps", "OnOpenLayer", { around = function(open, a1, a2, ...)
    local r = table.pack(open(a1, a2, ...))
    if a1 == VictoryRoadDeluxe.battle_bay_draft.SLOT or a1 == VictoryRoadDeluxe.battle_bay_draft.CARD then
      local ok, err = pcall(function()
        local B = VictoryRoadDeluxe.battle_bay_draft
        VictoryRoadDeluxe.battle_bay_draft_name(a1, a2) -- only if the setup did not (never twice)
        B.ready[a1 .. ":" .. a2] = true
        if a1 == B.SLOT then
          if B.slots[a2 + 1] ~= nil and B.mode ~= nil then
            VictoryRoadDeluxe.battle_bay_draft_draw_slot(a2)
          else
            funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, a1, a2, false)
          end
        else
          VictoryRoadDeluxe.battle_bay_draft_draw_candidate(a2)
        end
        if B.shown == nil or (B.shown[1] == a1 and B.shown[2] == a2) then
          VictoryRoadDeluxe.battle_bay_draft_cursor()
        end
      end)
      if not ok then
        VictoryRoadDeluxe.battle_bay_draft_log("card open error", tostring(err))
      end
    elseif a1 == VictoryRoadDeluxe.battle_bay_draft.ANCHOR then
      VictoryRoadDeluxe.battle_bay_draft_anchor_park(a2)
    elseif (a1 == VictoryRoadDeluxe.battle_bay_draft_pack.QUAD or a1 == VictoryRoadDeluxe.battle_bay_draft_pack.TXT or a1 == VictoryRoadDeluxe.battle_bay_draft_pack.CREST)
        and VictoryRoadDeluxe.battle_bay_draft.pk == nil then
      pcall(VictoryRoadDeluxe.battle_bay_draft_pack_priority, a1, a2) -- hidden until a pack opens
    elseif a1 == VictoryRoadDeluxe.battle_bay_draft_formation.QUAD or a1 == VictoryRoadDeluxe.battle_bay_draft_formation.TXT then
      pcall(VictoryRoadDeluxe.battle_bay_draft_formation_priority, a1, a2) -- drawn by the next Step (VictoryRoadDeluxe.battle_bay_draft_formation_render)
    elseif VictoryRoadDeluxe.battle_bay_draft_side_layer(a1) then
      local ok, err = pcall(VictoryRoadDeluxe.battle_bay_draft_side_opened, a1, a2)
      if not ok then
        VictoryRoadDeluxe.battle_bay_draft_log("side open error", tostring(err))
      end
    end
    return table.unpack(r, 1, r.n)
  end })

  Wrap("VictoryRoadDeluxe.battle_bay_draft_screen_wraps", "OnDecideFocus", { around = function(decide, a1, a2, ...)
    if a1 == VictoryRoadDeluxe.battle_bay_draft.ANCHOR then
      -- A pointer click is handled once by VictoryRoadDeluxe.battle_bay_draft_mouse.
      local B = VictoryRoadDeluxe.battle_bay_draft
      if B.mode ~= nil and B.mouse and B.ptr ~= nil and (B.mouseDecided or (B.ptr.owns() and B.ptr.at() ~= nil)) then
        return
      end
      if VictoryRoadDeluxe.battle_bay_draft.mode ~= nil then
        local ok, err = pcall(VictoryRoadDeluxe.battle_bay_draft_decide)
        if not ok then
          VictoryRoadDeluxe.battle_bay_draft_log("decide error", tostring(err))
        end
      end
      return
    end
    if VictoryRoadDeluxe.battle_bay_draft.filterCo ~= nil then
      return
    end
    if a1 == VictoryRoadDeluxe.battle_bay_draft.GRID and not VictoryRoadDeluxe.battle_bay_draft.bypass and VictoryRoadDeluxe.battle_bay_draft.mode == nil then
      local ok, mine = pcall(VictoryRoadDeluxe.battle_bay_draft_is_slot, a2)
      if ok and mine then
        local okr, err = pcall(VictoryRoadDeluxe.battle_bay_draft_start, a2)
        if not okr then
          VictoryRoadDeluxe.battle_bay_draft_log("start error", tostring(err))
          pcall(VictoryRoadDeluxe.battle_bay_draft_exit)
        end
        return
      end
    end
    return decide(a1, a2, ...)
  end })

  Wrap("VictoryRoadDeluxe.battle_bay_draft_screen_wraps", "OnFunction", { around = function(fn, a1, a2, ...)
    local B = VictoryRoadDeluxe.battle_bay_draft
    if B.mode ~= nil and (a1 == B.FN_UP or a1 == B.FN_DOWN or a1 == B.FN_LEFT or a1 == B.FN_RIGHT) then
      local dx = (a1 == B.FN_RIGHT and 1) or (a1 == B.FN_LEFT and -1) or 0
      local dy = (a1 == B.FN_UP and 1) or (a1 == B.FN_DOWN and -1) or 0
      local ok, err = pcall(VictoryRoadDeluxe.battle_bay_draft_move, dx, dy)
      if not ok then
        VictoryRoadDeluxe.battle_bay_draft_log("move error", tostring(err))
      end
      return 1
    end
    if B.mode ~= nil and a1 == B.FN_Y then
      -- The formation cannot be changed once chosen.
      return 1
    end
    if B.mode ~= nil and a1 == B.FN_AUTO then
      local ok, err = pcall(VictoryRoadDeluxe.battle_bay_draft_auto_key)
      if not ok then
        VictoryRoadDeluxe.battle_bay_draft_log("auto key error", tostring(err))
      end
      return 1
    end
    if B.mode ~= nil and (a1 == B.FN_KIT_PREVIOUS or a1 == B.FN_KIT_NEXT) then
      if B.mode == "pitch" or B.mode == "start" then
        local ok, err = pcall(VictoryRoadDeluxe.battle_bay_draft_kit_cycle, a1 == B.FN_KIT_NEXT and 1 or -1)
        if not ok then
          VictoryRoadDeluxe.battle_bay_draft_log("loadout key error", tostring(err))
        end
      end
      return 1
    end
    return fn(a1, a2, ...)
  end })

  Wrap("VictoryRoadDeluxe.battle_bay_draft_screen_wraps", "OnBack", { around = function(back, a1, a2, ...)
    if a1 == VictoryRoadDeluxe.battle_bay_draft.ANCHOR then
      if VictoryRoadDeluxe.battle_bay_draft.mode ~= nil then
        local ok, err = pcall(VictoryRoadDeluxe.battle_bay_draft_back)
        if not ok then
          VictoryRoadDeluxe.battle_bay_draft_log("back error", tostring(err))
        end
      end
      return 1
    end
    if a1 == VictoryRoadDeluxe.battle_bay_draft.GRID and VictoryRoadDeluxe.battle_bay_draft.mode == nil then
      -- A draft not played yet waits in the save slot.
      VRFW.host.command(VictoryRoadDeluxe.battle_bay_draft.LEAVE)
    end
    return back(a1, a2, ...)
  end })

  -- Handles going back from the difficulty window after a draft.
  -- The free-match script has no OnCloseEndLayer: Wrap leaves a missing global alone.
  Wrap("VictoryRoadDeluxe.battle_bay_draft_screen_wraps", "OnCloseEndLayer", { around = function(closeEnd, a1, a2, ...)
    local r = table.pack(closeEnd(a1, a2, ...))
    if a1 == VictoryRoadDeluxe.battle_bay_draft.DIFFWIN and VictoryRoadDeluxe.battle_bay_draft.used and VictoryRoadDeluxe.battle_bay_draft.mode == nil and VictoryRoadDeluxe.battle_bay_draft.refresh == nil then
      VictoryRoadDeluxe.battle_bay_draft.refresh = VictoryRoadDeluxe.battle_bay_draft.REFRESH_FRAMES
    end
    return table.unpack(r, 1, r.n)
  end })

  Wrap("VictoryRoadDeluxe.battle_bay_draft_screen_wraps", "SetupEmblemIcon", { around = function(setupIcon, a1, a2, a3, a4, ...)
    if type(a1) == "number" then
      VictoryRoadDeluxe.battle_bay_draft.slotArgs[a1] = {a2 or 0, a3, a4}
    end
    return setupIcon(a1, a2, a3, a4, ...)
  end })

  -- Draws the panel.
  Wrap("VictoryRoadDeluxe.battle_bay_draft_screen_wraps", "UpdateFormation", { around = function(formation, a1, a2, ...)
    local B = VictoryRoadDeluxe.battle_bay_draft
    local free = VictoryRoadDeluxe.battle_bay_draft_free()
    if B.mode ~= nil and (a2 ~= false or free) then
      local ok, err = pcall(VictoryRoadDeluxe.battle_bay_draft_panel_hold)
      if not ok then
        VictoryRoadDeluxe.battle_bay_draft_log("panel hold error", tostring(err))
      end
      return
    end
    if free and not B.ours then
      -- the native refresh draws the side being chosen with the tile under the cursor
      B.drawn[a2 ~= false] = a1
      if a1 == VictoryRoadDeluxe.battle_bay_draft_team() then
        B.side = a2 ~= false
      end
    end
    local ok, phase = false, nil
    if a1 == VictoryRoadDeluxe.battle_bay_draft_team() and (a2 ~= false or free) then
      -- asked before the panel is drawn: the draft that waits in the save slot is on the rows then
      ok, phase = VictoryRoadDeluxe.battle_bay_draft_info()
    end
    local r = table.pack(formation(a1, a2, ...))
    if a1 == VictoryRoadDeluxe.battle_bay_draft_team() and (a2 ~= false or free) then
      pcall(function()
        if not (ok and phase >= 2) then
          VictoryRoadDeluxe.battle_bay_draft_layer_visible((a2 ~= false) and B.LEFT or B.RIGHT, 11, false)
        end
      end)
    end
    return table.unpack(r, 1, r.n)
  end })

  -- the panel's tactics stay hidden while the Draft screen is open; outside it the Draft team shows its drafted tactics
  Wrap("VictoryRoadDeluxe.battle_bay_draft_screen_wraps", "UpdateTacticsLayer", { around = function(tactics, a1, a2, ...)
    if VictoryRoadDeluxe.battle_bay_draft.mode ~= nil and (a2 ~= false or VictoryRoadDeluxe.battle_bay_draft_free()) then
      return
    end
    local r = table.pack(tactics(a1, a2, ...))
    local ok, err = pcall(VictoryRoadDeluxe.battle_bay_draft_panel_tactics, a1, a2 and true or false) -- as the retail: a2 = the left panel
    if not ok then
      VictoryRoadDeluxe.battle_bay_draft_log("panel tactics error", tostring(err))
    end
    return table.unpack(r, 1, r.n)
  end })
end
