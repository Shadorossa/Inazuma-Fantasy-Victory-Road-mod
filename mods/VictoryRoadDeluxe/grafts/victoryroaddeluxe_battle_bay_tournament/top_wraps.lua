-- Top menu part
--@lib vrfw_block_helpers.lua#Wrap
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}


do
  Wrap("VictoryRoadDeluxe.battle_bay_tournament_top_wraps", "OnInit", { around = function(init, ...)
    VictoryRoadDeluxe.battle_bay_tournament_state.setup_frames = 0
    local ok, done = pcall(VictoryRoadDeluxe.battle_bay_tournament_sync)
    if not ok then
      VictoryRoadDeluxe.battle_bay_tournament_log("sync error", tostring(done))
    elseif not done then
      VictoryRoadDeluxe.battle_bay_tournament_state.sync, VictoryRoadDeluxe.battle_bay_tournament_state.sync_frames = true, 0   -- scripts busy: retried from Step
    end
    -- Top bar step victoryroaddeluxe_battle_bay_tournament
    if VictoryRoadDeluxe.battle_bay_tournament_host.step ~= nil and type(VRFW.top_bar.step) == "function" then
      local oks, go = pcall(VRFW.top_bar.step, VictoryRoadDeluxe.battle_bay_tournament_host.step)
      if oks and go then
        VictoryRoadDeluxe.battle_bay_tournament_state.step, VictoryRoadDeluxe.battle_bay_tournament_state.frames, VictoryRoadDeluxe.battle_bay_tournament_state.want = true, 0, false
        VictoryRoadDeluxe.battle_bay_tournament_log("top bar step: the campaign row in tournament mode")
      end
    end
    return init(...)
  end })

  Wrap("VictoryRoadDeluxe.battle_bay_tournament_top_wraps", "OnDecideFocus", { around = function(decide, a1, a2, ...)
    if VictoryRoadDeluxe.battle_bay_tournament_state.open then
      -- A decide on another layer (the menu focus came back over the anchor) is the overlay's Enter too.
      if a1 ~= VictoryRoadDeluxe.battle_bay_tournament.ANCHOR then
        if VictoryRoadDeluxe.battle_bay_tournament_state.stray_decide ~= a1 then
          VictoryRoadDeluxe.battle_bay_tournament_state.stray_decide = a1
          VictoryRoadDeluxe.battle_bay_tournament_log("overlay keys: decide on layer " .. tostring(a1) .. ": taken as the overlay's Enter, the anchor focused")
        end
        VictoryRoadDeluxe.battle_bay_tournament_focus_anchor()
      end
      VictoryRoadDeluxe.battle_bay_tournament_on_enter()
      return 1
    end
    if (a1 == VictoryRoadDeluxe.battle_bay_tournament.LIST_MID or a1 == VictoryRoadDeluxe.battle_bay_tournament.LIST_SMALL) and VictoryRoadDeluxe.battle_bay_tournament_host.name == "bb_stadium_top_menu" then
      local okl, info = pcall(GetLitItemInfo, a1, a2)
      if okl and info ~= nil and info.menuObjectName == VictoryRoadDeluxe.battle_bay_tournament.ROW_CAMPAIGN then
        local mode = VictoryRoadDeluxe.battle_bay_tournament_state.row_mode
        VictoryRoadDeluxe.battle_bay_tournament_state.row_mode = nil
        -- A Modes hub card (Campaign, Tournament or League) pressed this row: its mark names what it asks for, and the
        -- option chosen on the card (Continue / New game) what to do with the saved run (top_entry.lua).
        local card = VictoryRoadDeluxe.battle_bay_tournament_card_format()
        if card ~= nil then
          local args = table.pack(a1, a2, ...)
          return VictoryRoadDeluxe.battle_bay_tournament_card_start(card, function()
            VictoryRoadDeluxe.battle_bay_tournament_state.grid_watch = 0
            return decide(table.unpack(args, 1, args.n))
          end)
        end
        local t = mode == "tournament"
        if mode == nil then
          local ti = VictoryRoadDeluxe.battle_bay_tournament_info()
          t = ti.active == true or ti.ended == true
        end
        if t then
          funcLuaCommand(@crc:CMND_SND_PLAY_SE@, @crc:sy0000@)
          local ok, err = pcall(VictoryRoadDeluxe.battle_bay_tournament_entry_tournament)
          if not ok then
            VictoryRoadDeluxe.battle_bay_tournament_log("entry error", tostring(err))
          end
          return 1
        end
        VictoryRoadDeluxe.battle_bay_tournament_state.grid_watch = 0
      end
    end
    return decide(a1, a2, ...)
  end })

  Wrap("VictoryRoadDeluxe.battle_bay_tournament_top_wraps", "OnBack", { around = function(back, a1, ...)
    -- Back on the league hub dashboard = exit (its coroutine closes the overlay).
    if VictoryRoadDeluxe.battle_bay_tournament_state.open and (VictoryRoadDeluxe.battle_bay_tournament_hub_key("back") or VictoryRoadDeluxe.battle_bay_tournament_hub_calendar_key("back")) then
      return 1
    end
    if VictoryRoadDeluxe.battle_bay_tournament_state.open and VictoryRoadDeluxe.battle_bay_tournament_state.section then
      VictoryRoadDeluxe.battle_bay_tournament_state.section = false
      funcLuaCommand(@crc:CMND_SND_PLAY_SE@, @crc:sy0006@)
      return 1
    end
    if VictoryRoadDeluxe.battle_bay_tournament_state.open then
      funcLuaCommand(@crc:CMND_SND_PLAY_SE@, @crc:sy0006@)
      -- Leaving an ended run's last screens forgets it.
      VictoryRoadDeluxe.battle_bay_tournament_info_no_ended()
      VictoryRoadDeluxe.battle_bay_tournament_close()
      return 1
    end
    return back(a1, ...)
  end })

  -- The badge's retail setup, then the running run's next match over it. The overlay's input anchor opens with the menu
  -- (its layer group) and takes no focus until the overlay opens.
  Wrap("VictoryRoadDeluxe.battle_bay_tournament_top_wraps", "OnSetupLayer", { around = function(setup_layer, a1, a2, ...)
    local r = table.pack(setup_layer(a1, a2, ...))
    if a1 == VictoryRoadDeluxe.battle_bay_tournament.ANCHOR and not VictoryRoadDeluxe.battle_bay_tournament_state.open then
      funcLuaMenuCommand(@crc:CMND_SET_ENABLE_CTRL_FOCUS@, a1, false)
    elseif a1 == VictoryRoadDeluxe.battle_bay_tournament.BADGE then
      local ok, err = pcall(VictoryRoadDeluxe.battle_bay_tournament_next_badge, VictoryRoadDeluxe.battle_bay_tournament_info(), a2)
      if not ok then
        VictoryRoadDeluxe.battle_bay_tournament_log("badge error", tostring(err))
      end
    end
    return table.unpack(r, 1, r.n)
  end })

  Wrap("VictoryRoadDeluxe.battle_bay_tournament_top_wraps", "OnFunction", { around = function(fn, a1, a2, ...)
    if VictoryRoadDeluxe.battle_bay_tournament_state.open then
      -- League hub side menu keys (Up / Down / L1 / R1) and the left click.
      if VictoryRoadDeluxe.battle_bay_tournament_hub_key("function", a1) or VictoryRoadDeluxe.battle_bay_tournament_hub_calendar_key("function", a1) then
        return 1
      end
      -- The arrows have their own ids (dashboard focus)
      if a1 == VictoryRoadDeluxe.battle_bay_tournament.HUB.FN_LEFT then
        a1 = VictoryRoadDeluxe.battle_bay_tournament.FN_PREV
      elseif a1 == VictoryRoadDeluxe.battle_bay_tournament.HUB.FN_RIGHT then
        a1 = VictoryRoadDeluxe.battle_bay_tournament.FN_NEXT
      end
      if a1 == VictoryRoadDeluxe.battle_bay_tournament.FN_PREV then
        VictoryRoadDeluxe.battle_bay_tournament_turn(-1)
      elseif a1 == VictoryRoadDeluxe.battle_bay_tournament.FN_NEXT then
        VictoryRoadDeluxe.battle_bay_tournament_turn(1)
      elseif a1 == VictoryRoadDeluxe.battle_bay_tournament.FN_WATCH then
        VictoryRoadDeluxe.battle_bay_tournament_watch_start()
      end
      return 1
    end
    return fn(a1, a2, ...)
  end })

  -- frame-calls: the waits (S.step, S.want, S.sync) ask the game only while one runs, at most 600 Steps; the hub pointer reads input only while the hub waits for a pick
  Wrap("VictoryRoadDeluxe.battle_bay_tournament_top_wraps", "Step", { around = function(step, ...)
    local r = { step(...) }
    local S = VictoryRoadDeluxe.battle_bay_tournament_state
    if S.setup_frames ~= nil then
      S.setup_frames = S.setup_frames + 1
      if S.setup_frames >= VictoryRoadDeluxe.battle_bay_tournament_setup_frames then
        S.setup_frames = nil
        local okc, errc = pcall(VictoryRoadDeluxe.battle_bay_tournament_setup_check)
        if not okc then
          VictoryRoadDeluxe.battle_bay_tournament_logger().once("setup_check_error", "setup check error", tostring(errc))
        end
      end
    end
    if S.open and S.champ then
      pcall(VictoryRoadDeluxe.battle_bay_tournament_champion_step)
    end
    if S.open and S.focus_watch ~= nil then
      local okf, errf = pcall(VictoryRoadDeluxe.battle_bay_tournament_focus_watch)
      if not okf then
        S.focus_watch = nil
        VictoryRoadDeluxe.battle_bay_tournament_logger().once("overlay_keys_error", "overlay keys error", tostring(errf))
      end
    end
    -- The group-stage child menu, opened after an earlier one closed.
    local okg, errg = pcall(VictoryRoadDeluxe.battle_bay_tournament_groups_step)
    if not okg then
      VictoryRoadDeluxe.battle_bay_tournament_logger().once("groups_menu_error", "groups menu error", tostring(errg))
    end
    -- The bracket screen (tree page), opened after an earlier one closed.
    local okt, errt = pcall(VRFW.bracket.step)
    if not okt then
      VictoryRoadDeluxe.battle_bay_tournament_logger().once("tree_menu_error", "bracket menu error", tostring(errt))
    end
    if S.sync then
      S.sync_frames = S.sync_frames + 1
      local ok, done = pcall(VictoryRoadDeluxe.battle_bay_tournament_sync)
      if ok and done then
        S.sync = false
        -- the Campaign has its fields back only now
        VictoryRoadDeluxe.battle_bay_play_run_sets("battle bay hub, late sync")
      elseif S.sync_frames > 600 then
        S.sync = false
      end
    end
    local okp, errp = pcall(VictoryRoadDeluxe.battle_bay_tournament_hub_pointer_step)
    if not okp then
      S.hub_ptr, S.hub_zones = nil, nil   -- off until the hub is drawn again
      VictoryRoadDeluxe.battle_bay_tournament_logger().once("hub_pointer_error", "hub pointer error", tostring(errp))
    end
    if S.co ~= nil then
      local ok, err = coroutine.resume(S.co)
      if not ok then
        VictoryRoadDeluxe.battle_bay_tournament_log("error", tostring(err))
      end
      if not ok or coroutine.status(S.co) == "dead" then
        S.co = nil
      end
    elseif S.step and not S.open then
      S.frames = S.frames + 1
      if S.frames > 600 then
        S.step = false
      elseif S.frames > 20 and funcLuaMenuCommand(@crc:CMND_IS_CTRL_FOCUS_ACTIVE@, VictoryRoadDeluxe.battle_bay_tournament.LIST_MID) == true
        and funcLuaCommand(@crc:CMND_BRIGHT_IS_FADE@) ~= true then
        S.step = false
        local ok, err = pcall(VictoryRoadDeluxe.battle_bay_tournament_decide_row)
        if not ok then
          VictoryRoadDeluxe.battle_bay_tournament_log("top bar step error", tostring(err))
        end
      end
    elseif S.want and not S.open then
      S.frames = S.frames + 1
      -- On a host with `cover` the screen stays black until the bracket is up, then fades in once.
      local cover = VictoryRoadDeluxe.battle_bay_tournament_host.cover == true
      if cover then
        funcLuaCommand(VRFW.commands.FADE, 1, 0)
      end
      if S.frames > 600 then
        S.want = false
        if cover then
          funcLuaCommand(VRFW.commands.FADE, 0, 0.3)
        end
      elseif S.frames > (cover and 2 or 20) and VictoryRoadDeluxe.battle_bay_tournament_host.ready()
        and (cover or funcLuaCommand(@crc:CMND_BRIGHT_IS_FADE@) ~= true) then
        S.want = false
        local ok, err = pcall(VictoryRoadDeluxe.battle_bay_tournament_open, S.want_page or -1)
        if not ok then
          VictoryRoadDeluxe.battle_bay_tournament_log("overlay error", tostring(err))
        end
        if cover then
          funcLuaCommand(VRFW.commands.FADE, 0, 0.3)
          VictoryRoadDeluxe.battle_bay_tournament_log("results shown under the cover after", S.frames, "Steps")
        end
      end
    end
    return table.unpack(r)
  end })
end
