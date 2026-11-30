-- ===== EVT victoryroaddeluxe_player_page bank BEGIN =====
VictoryRoadDeluxe.page_bank = VictoryRoadDeluxe.page_bank or {hid = {}, on = false}
do
  local B = VictoryRoadDeluxe.page_bank
  B.PLATE_MENU = 1427722143                         -- personal_plate_menu
  B.PAGE = 878737202                                -- team11_01_personal_plate (in personal_plate_menu)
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
        L(855005857, rec[1], rec[2], true)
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
            L(855005857, l, i, false)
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
  B.late = false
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
        L(1129326309, B.PLATE_MENU)                                -- suspend (the retail ClosePersonalPlate command)
        pcall(AskShown)                                            -- the bank's own change of the plate: asked once
        if not B.formSusp then
          Log("formation suspend")
        end
        B.formSusp = true
      end
    elseif B.formSusp then
      B.formSusp = false
      if B.open and PlateUp() then
        L(1453710531, B.PLATE_MENU)                                -- resume (the retail OpenPersonalPlate command)
        pcall(AskShown)
        if B.leftOpen then
          VRFW.host.command(830228314, B.PLATE_MENU, "PlayOffsetAnimCharaBankPersonalPlate", true)
          B.leftOpen = false
        end
        Log("formation resume")
      end
    end
  end


  -- B.install sets every wrapper
  function B.install()
    -- frame-calls: loop left: B.step asks IS_EXIST / IS_OPEN / IS_VISIBLE of every lineup card layer instance each frame (~1.25 k/s)
    for _, fname in ipairs({"PostStep", "Step"}) do
      if type(_ENV[fname]) == "function" then
        VRFW.host.wrap(fname, function(orig)
          return function(...)
            B.inStep = true
            local r = table.pack(orig(...))        -- the original first
            B.inStep = false
            B.frames = B.frames + 1
            -- a menu opened or closed somewhere: the plate's state asked once, when a finalized menu is surely gone
            if B.presenceAt ~= nil and B.frames - B.presenceAt >= B.PRESENCE_SETTLE then
              B.presenceAt = nil
              pcall(AskShown)
              pcall(B.sync)
            end
            return table.unpack(r, 1, r.n)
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
      VRFW.host.wrap(fname, function(orig)
        return function(a1, ...)
          local r = table.pack(orig(a1, ...))
          if B.LAYER_SET[a1] and B.shown then   -- a lineup layer opened under the shown page: hidden as well
            pcall(B.sync)
          end
          return table.unpack(r, 1, r.n)
        end
      end)
    end
    for _, fname in ipairs({"FinalizeMenu", "OnCloseLayer"}) do
      VRFW.host.wrap(fname, function(orig)
        return function(...)
          local r = table.pack(orig(...))
          if next(B.hid) ~= nil and (fname == "FinalizeMenu" or not Want()) then
            pcall(B.restore, fname)
          end
          return table.unpack(r, 1, r.n)
        end
      end)
    end
    VRFW.host.wrap("ChangeActiveUI", function(orig)
      return function(a1, ...)
        local r = table.pack(orig(a1, ...))     -- the original first
        if type(a1) == "number" and a1 ~= B.ui then
          B.ui = a1
          Log("ui", a1)
        end
        pcall(B.sync)
        return table.unpack(r, 1, r.n)
      end
    end)
    -- The retail OpenPersonalPlate resumes the plate and opens it as a menu. A plate the bank only suspended is up
    -- already, and its second open ran the plate's whole set-up again (owner log 17:33: «menu 0x55194F9F opened again
    -- while it is up», a slow frame of 8,782 commands): such a plate is only resumed (owner 2026-11-29), and sent to its
    -- first page when it is not on it, as the open did (one call).
    local function without_plate_open(real)
      return function(id, menu, ...)
        if id == VRFW.commands.OPEN_MENU_OBJECT and menu == B.PLATE_MENU then
          B.openSkipped = true
          return nil
        end
        return real(id, menu, ...)
      end
    end
    local function first_page()
      local page = VRFW.host.command(VRFW.commands.CROSS_CALL, B.PLATE_MENU, "GetNowPageIdx")
      if type(page) ~= "number" or page == 0 then
        return
      end
      local first = type(VictoryRoadDeluxe.bank_first_page_type) == "function" and VictoryRoadDeluxe.bank_first_page_type() or 0
      L(VRFW.commands.SET_PERSONAL_PLATE_PAGE_FROM_CHARA_BANK, 0, first, false)
      Log("plate resumed on page", page, "sent to page 0")
    end
    VRFW.host.wrap("OpenPersonalPlate", function(orig)
      return function(...)
        local r
        B.openSkipped = false
        if VRFW.host.menu_command(VRFW.commands.IS_EXIST_MENU_OBJECT, B.PLATE_MENU) == true then
          r = table.pack(VRFW.host.with_function("funcLuaCommand", without_plate_open, orig, ...))
          if B.openSkipped then
            pcall(first_page)
          end
        else
          r = table.pack(orig(...))
        end
        B.open = true
        B.leftOpen = B.ui == 1
        pcall(AskShown)
        pcall(B.sync)
        return table.unpack(r, 1, r.n)
      end
    end)
    VRFW.host.wrap("ClosePersonalPlate", function(orig)
      return function(...)
        B.open = false
        B.formSusp = false
        B.leftOpen = false
        local r = table.pack(orig(...))
        pcall(AskShown)
        pcall(B.sync)
        return table.unpack(r, 1, r.n)
      end
    end)
    VRFW.host.wrap("SetNameSearchInputEnabled", function(orig)
      return function(a1, ...)
        local keep = a1 == true and VictoryRoadDeluxe.PAGE_BANK_KEEP_ON_SEARCH ~= false and B.ui ~= 1 and PageShown()
        local r = table.pack(orig(a1, ...))
        if keep then
          L(1453710531, B.PLATE_MENU)                                -- the retail suspend undone: the page stays
          Log("search keep")
        end
        pcall(AskShown)
        pcall(B.sync)
        return table.unpack(r, 1, r.n)
      end
    end)
  end

  -- The bank's engine command entry is set after every patch ran
  B.POINTER_MOVED = { [3272825600] = true, [879171363] = true }   -- the pointer-moved command ids (two game builds)
  B.cmdWrapped = B.cmdWrapped or {}
  local function WrapMenuCommand(f)
    if type(f) ~= "function" or B.cmdWrapped[f] then
      return f
    end
    local w = function(id, ...)
      if not B.late then
        B.late = true
        local ok, err = pcall(B.install)
        Log("install late", tostring(ok), tostring(err))
      end
      if B.POINTER_MOVED[id] and B.inStep and B.ui == 0 and VictoryRoadDeluxe.PAGE_BANK_POINTER_KEEP ~= false then
        local moved = f(id, ...)
        if moved and Want() then
          -- Runs the retail test that follows.
          local okx, x = pcall(f, 558229292, 10)
          local w = VRFW.host.command(4207852906, 2)
          if okx and type(x) == "number" and type(w) == "number" and x - w / 2 >= 0 then
            return false                                             -- right half: no switch to the lineup
          end
        end
        return moved
      end
      return f(id, ...)
    end
    B.cmdWrapped[w] = true
    return w
  end
  local cur = rawget(_ENV, "funcLuaMenuCommand")
  if type(cur) == "function" then
    rawset(_ENV, "funcLuaMenuCommand", WrapMenuCommand(cur))
  else
    local mt = getmetatable(_ENV)
    if mt == nil then
      mt = {}
      setmetatable(_ENV, mt)
    end
    local prev = mt.__newindex
    mt.__newindex = function(t, k, v)
      if k == "funcLuaMenuCommand" then
        v = WrapMenuCommand(v)
      end
      if prev == nil then
        rawset(t, k, v)
      elseif type(prev) == "function" then
        prev(t, k, v)
      else
        prev[k] = v
      end
    end
  end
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
