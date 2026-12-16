-- ===== EVT victoryroaddeluxe_player_page bank BEGIN =====
VictoryRoadDeluxe.page_bank = VictoryRoadDeluxe.page_bank or {hid = {}, on = false}
do
  local B = VictoryRoadDeluxe.page_bank
  B.PLATE_MENU = @crc:personal_plate_menu@                         -- personal_plate_menu
  B.PAGE = @crc:team11_01_personal_plate@                                -- team11_01_personal_plate (in personal_plate_menu)
  B.LAYERS = {@crc:team14_03_formation_frame@, @crc:team00_01_chara_card_for_soccer@,
    @crc:team00_01_chara_card_for_leader@, @crc:team00_01_chara_card_for_move@, @crc:team00_01_p1_chara_card_blank@,
    @crc:team00_01_p1_chara_card_blank_for_leader@, @crc:soccer11_12_formation_button@,
    @crc:soccer11_19_formation_team_build_button@, @crc:team14_04_team_dock_change_guide@,
    @crc:team14_06_active_ui_change_guide@, @crc:cmn01_10_new_icon@, @crc:cmn01_10_new_icon_leader@,
    @crc:cmn01_10_new_icon_move@, @crc:soccer11_40_synergy_attachment_button_pillar@,
    @crc:soccer11_40_synergy_attachment_button_flag@, @crc:vroad02_03_seasonal_cap_plate_small@,
    @crc:vroad01_51_tournament_team_icon@}
  B.MAX_INST = 32
  B.frames = 0
  B.PRESENCE_SETTLE = 30                            -- frames after a menu change (as VRFW.menu.presence settles)
  B.STEM = "@STEM@"                                 -- the bank menu this copy of the block runs in

  local L = VRFW.host.menu_command
  local Log = VRFW.logger.new("PageBank")

  -- Whether the plate's stats page shows, as the plate last told (menu event B.EVENT, sent by the player page when it
  -- changes) or as asked once when this bank starts or a menu opens or closes: nothing is asked every frame.
  B.EVENT = "VictoryRoadDeluxe.plate_page_shown"
  B.shown = false
  local function PlateUp()
    return VRFW.menu.presence.ask(@crc:CMND_IS_EXIST_MENU@, B.PLATE_MENU)
  end
  local function AskShown()
    B.shown = PlateUp() and L(@crc:CMND_IS_LAYER_VISIBLE@, B.PAGE, 0, B.PLATE_MENU) == true
  end

  local function Want()
    if VictoryRoadDeluxe.PAGE_BANK_OFF == true then
      return false
    end
    if not B.shown then
      return false, "stats hidden"
    end
    return true, "stats shown"
  end

  function B.restore(why)
    local n = 0
    for key, rec in pairs(B.hid) do
      if VRFW.host.layer_exists(rec[1]) and VRFW.host.layers.open(rec[1], rec[2]) then
        L(@crc:CMND_SET_LAYER_VISIBLE@, rec[1], rec[2], true)
        L(@crc:CMND_END_BLY_DETAIL_TITLE@, rec[1], rec[2], true)
      end
      B.hid[key] = nil
      n = n + 1
    end
    if n > 0 or B.on then
      Log("restore", n, tostring(why))
    end
    B.on = false
  end

  -- Hides the bank's lineup layers while the plate's stats page shows, or gives them back once it does not: run when the
  -- plate tells of a change, when one of those layers opens and when the bank's side changes, never every frame.
  function B.sync()
    -- the formation-side rule first (B.ui_sync below)
    if B.ui_sync ~= nil then
      pcall(B.ui_sync)
    end
    local want, why = Want()
    if not want then
      if B.on or next(B.hid) ~= nil then
        B.restore(why)
      end
      return
    end
    B.on = true
    local n = 0
    for _, l in ipairs(B.LAYERS) do
      if VRFW.host.layer_exists(l) then
        for i = 0, B.MAX_INST - 1 do
          if not VRFW.host.layers.open(l, i) then                                     -- the instances end here
            break
          end
          if VRFW.host.layers.shown(l, i) then                                        -- hide it and remember it
            L(@crc:CMND_SET_LAYER_VISIBLE@, l, i, false)
            -- a hidden card's mouse zone is off too (it would take the engine focus on hover)
            L(@crc:CMND_END_BLY_DETAIL_TITLE@, l, i, false)
            B.hid[l * 64 + i] = {l, i}
            n = n + 1
          end
        end
      end
    end
    if n > 0 then
      Log("hide", n, why)
    end
  end


  B.ui = 0
  B.open = false
  B.formSusp = false
  B.leftOpen = false

  local function PageShown()
    return B.shown
  end

  function B.ui_sync()
    if VictoryRoadDeluxe.PAGE_BANK_FORMATION_HIDE == false then
      return
    end
    if B.ui == 1 then
      if B.open and PageShown() then
        L(VRFW.commands.MENU_HIDE_SUSPEND, B.PLATE_MENU)                                -- suspend (the retail ClosePersonalPlate command)
        pcall(AskShown)                                            -- the bank's own change of the plate: asked once
        if not B.formSusp then
          Log("formation suspend")
        end
        B.formSusp = true
      end
    elseif B.formSusp then
      B.formSusp = false
      if B.open and PlateUp() then
        L(VRFW.commands.MENU_SHOW_RESUME, B.PLATE_MENU)                                -- resume (the retail OpenPersonalPlate command)
        pcall(AskShown)
        if B.leftOpen then
          VRFW.host.command(VRFW.commands.CROSS_CALL, B.PLATE_MENU, "PlayOffsetAnimCharaBankPersonalPlate", true)
          B.leftOpen = false
        end
        Log("formation resume")
      end
    end
  end


  -- fn runs at `phase` ("before": fn(...); "after": fn(results, ...)) of the bank's function `name`.
  local function on(name, phase, fn)
    VRFW.host.on(B.STEM, name, {id = "VictoryRoadDeluxe.page_bank_" .. name .. "_" .. phase, phase = phase, fn = fn})
  end

  -- B.install sets every handler (the same ids replace them: safe to run again)
  function B.install()
    for _, fname in ipairs({"PostStep", "Step"}) do
      if type(_ENV[fname]) == "function" then
        on(fname, "before", function()
          B.inStep = true
        end)
        on(fname, "after", function()
          B.inStep = false
          B.frames = B.frames + 1
          -- a menu opened or closed somewhere: the plate's state asked once, when a finalized menu is surely gone
          if B.presenceAt ~= nil and B.frames - B.presenceAt >= B.PRESENCE_SETTLE then
            B.presenceAt = nil
            pcall(AskShown)
            pcall(B.sync)
          end
        end)
        break
      end
    end
    B.LAYER_SET = {}
    for _, l in ipairs(B.LAYERS) do
      B.LAYER_SET[l] = true
    end
    for _, fname in ipairs({"OnOpenLayer", "OnOpenEndLayer"}) do
      on(fname, "after", function(_, layer)
        if B.LAYER_SET[layer] and B.shown then   -- a lineup layer opened under the shown page: hidden as well
          pcall(B.sync)
        end
      end)
    end
    for _, fname in ipairs({"FinalizeMenu", "OnCloseLayer"}) do
      on(fname, "after", function()
        if next(B.hid) ~= nil and (fname == "FinalizeMenu" or not Want()) then
          pcall(B.restore, fname)
        end
      end)
    end
    on("ChangeActiveUI", "after", function(_, ui)
      if type(ui) == "number" and ui ~= B.ui then
        B.ui = ui
        Log("ui", ui)
      end
      pcall(B.sync)
    end)
    -- The retail OpenPersonalPlate (the bank's stats key, CMD_FUNC3) resumes the plate and opens it as a menu, whole:
    -- the open is what shows the plate's layers again. The plate is often up already (the team dock opened it, or the
    -- bank suspended it at its last «Hide stats»), and the resume alone shows nothing (2026-12-01: with the open left
    -- out, 9b8ba6e22, the key only flipped the guide to «Hide stats» over an empty right side). Nothing here calls into
    -- the plate's script (2026-11-30: a cross-call of the plate's GetNowPageIdx crashed the game).
    on("OpenPersonalPlate", "after", function()
      B.open = true
      B.leftOpen = B.ui == 1
      pcall(AskShown)
      pcall(B.sync)
    end)
    on("ClosePersonalPlate", "before", function()
      B.open = false
      B.formSusp = false
      B.leftOpen = false
    end)
    on("ClosePersonalPlate", "after", function()
      pcall(AskShown)
      pcall(B.sync)
    end)
    on("SetNameSearchInputEnabled", "before", function(enabled)
      B.keepSearch = enabled == true and VictoryRoadDeluxe.PAGE_BANK_KEEP_ON_SEARCH ~= false and B.ui ~= 1 and PageShown()
    end)
    on("SetNameSearchInputEnabled", "after", function()
      if B.keepSearch then
        B.keepSearch = false
        L(VRFW.commands.MENU_SHOW_RESUME, B.PLATE_MENU)                                -- the retail suspend undone: the page stays
        Log("search keep")
      end
      pcall(AskShown)
      pcall(B.sync)
    end)
  end

  -- The pointer moving in the right half of the screen while the plate shows does not switch the bank to its lineup.
  B.POINTER_MOVED = {VRFW.commands.POINTER_MOVED, VRFW.commands.POINTER_MOVED_BY_MOUSE}   -- the pointer-moved commands (two game builds)
  B.SCREEN_WIDTH = 4207852906   -- a game command whose name is not known: (2) -> the screen's width in pointer units
  VRFW.host.hook_command(B.POINTER_MOVED, function(nxt, id, ...)
    local moved = nxt(id, ...)
    if moved and B.inStep and B.ui == 0 and VictoryRoadDeluxe.PAGE_BANK_POINTER_KEEP ~= false and Want() then
      -- Runs the retail test that follows.
      local okx, x = pcall(VRFW.host.menu_command, VRFW.commands.POINTER_POSITION, 10)
      local w = VRFW.host.command(B.SCREEN_WIDTH, 2)
      if okx and type(x) == "number" and type(w) == "number" and x - w / 2 >= 0 then
        return false                                             -- right half: no switch to the lineup
      end
    end
    return moved
  end, "VictoryRoadDeluxe.page_bank_pointer", {menu = true})
  B.install()
  -- at the bank's start (no engine call at load): the plate's news, a menu opened or closed anywhere (the plate itself
  -- among them), and the plate's state asked once
  VRFW.host.install_at_init(function()
    -- the plate's news, and a menu opened or closed anywhere (the plate itself among them): the state asked once
    local here = VRFW.host.script()
    if here ~= nil and VRFW.menu_event ~= nil then
      VRFW.menu_event.on(B.EVENT, VRFW.crc32(here), "VictoryRoadDeluxe.page_bank", function(shown)
        B.shown = shown == true and PlateUp()
        pcall(B.sync)
      end)
    end
    VRFW.menu.presence.on_change("VictoryRoadDeluxe.page_bank", function()
      B.presenceAt = B.frames
    end)
    B.presenceAt = nil
    pcall(AskShown)
    pcall(B.sync)
  end)
end
-- ===== EVT victoryroaddeluxe_player_page bank END =====
