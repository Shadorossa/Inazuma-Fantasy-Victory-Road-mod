-- ===== EVT inarogue dock BEGIN =====
-- game's own "Plantilla de equipo" is the run's squad screen.
VictoryRoadDeluxe = VictoryRoadDeluxe or {}
VictoryRoadDeluxe.InaRogue = VictoryRoadDeluxe.InaRogue or {}
do
@COMMON@
  VictoryRoadDeluxe.InaRogue.dock = IRD
  local BLOCKED = {[2294853123] = true, [4219711668] = true, [3620553157] = true}  -- L1/R1, active team, tournament
  local GUIDE_LINE, GUIDE_NODE = @crc:mainmenu90_05_content_guide_line01@, @crc:_text_guide01@   -- mainmenu90_05_content_guide_line01 / _text_guide01
  local SET_HEADER, HEADER_TEXT = 2865764598, 1923260944 -- retail header text "Plantilla de equipo"
  local L1R1 = {[@crc:CMD_FUNCL1@] = true, [@crc:CMD_FUNCR1@] = true, [@crc:CMD_FUNC3@] = true}   -- CMD_FUNCL1 / R1 / FUNC3 guides
  local DOCK_MENU, COMMON_TOP = @crc:soccer_team_dock_menu@, @crc:team_dock_common_top_menu@      -- soccer_team_dock_menu / team_dock_common_top_menu
  local KEY_KIND = 4081600465                            -- retail team kind the dock opens with (1 = 5v5)
  local PLAYED = 23
  local M = {
    RESULT = @crc:VictoryRoadDeluxe.InaRogue.result@, GF = @crc:VictoryRoadDeluxe.InaRogue.goals_for@, GA = @crc:VictoryRoadDeluxe.InaRogue.goals_against@, PROBE = @crc:VictoryRoadDeluxe.InaRogue.probe@, STATE = @crc:VictoryRoadDeluxe.InaRogue.state@,
    PRE_MATCH = @crc:CMND_SET_PRE_MATCH_SOCCER_GAME_ID@,      -- CMND_SET_PRE_MATCH_SOCCER_GAME_ID (game)
    RESERVE = @crc:CMND_RESERVE_SOCCER@,        -- CMND_RESERVE_SOCCER (game, stadium, difficulty)
    RETURN = @crc:CMND_VRFW_BATTLE_RETURN@,
    UNIFORM = @crc:CMND_VRFW_TEAM_UNIFORM@,
    CLOSE = @crc:CMND_CLOSE_MENU_OBJECT@, FADE = 609722083, FADE_DONE = 2259183189, FADE_BUSY = 2736534827,
    SE_OK = @crc:sy0000@,
  }
  local TM = {
    ASK = {@crc:inarogue_ird_ask_play@},
    FEW11 = {@crc:inarogue_ird_few11@},
    FEW5 = {@crc:inarogue_ird_few5@},
    FOREIGN = {@crc:inarogue_ird_foreign_play@},
    FAIL = {@crc:inarogue_ird_fail@},
    K5 = {@crc:inarogue_ird_kind5@},
    K11 = {@crc:inarogue_ird_kind11@},
    KBOSS = {@crc:inarogue_ird_kindboss@},
    KELITE = {@crc:inarogue_ird_kindelite@},
  }

  --@lib vrfw_menu_kit.lua#call

  local function relink(why)
    local ok, n = pcall(IRD.link5)
    if not ok then
      IRD.log("link error", tostring(n))
      return 0
    end
    if n > 0 then
      IRD.log("5v5 linked to the 11v11", why, n)
      if (FootballReforged ~= nil and type(FootballReforged.friendly_dock) == "table") and type(FootballReforged.friendly_dock.refresh_all) == "function" then
        pcall(FootballReforged.friendly_dock.refresh_all)
        if IRD.pachanga() and type(FootballReforged.friendly_dock.hide_ts) == "function" then
          pcall(FootballReforged.friendly_dock.hide_ts)
        end
      end
    end
    return n
  end

  local function header()
    IRD.points()
    local base = VRFW.host.command(@crc:CMND_TEXT_GET@, HEADER_TEXT)
    base = (type(base) == "string") and base or ""
    if IRD.pachanga() and (FootballReforged ~= nil and type(FootballReforged.friendly_dock) == "table") and type(FootballReforged.friendly_dock.text) == "function" then
      local ok2, p = pcall(FootballReforged.friendly_dock.text, "HEADER")
      if ok2 and type(p) == "string" and p ~= "" then
        base = base .. " · " .. p
      end
    end
    VRFW.host.menu_command(SET_HEADER, 5, base .. " · " .. IRD.points_text())
  end

  -- answers the friendly dock's questions while this dock is InaRogue's (VRFW.team_dock)
  local function answer_friendly_dock()
    if type(VRFW.team_dock) ~= "table" then
      return
    end
    VRFW.team_dock.on("type_switch_allowed", "VictoryRoadDeluxe.InaRogue", function()
      return IRD.on and true or nil
    end)
    VRFW.team_dock.on("dock_move_blocked", "VictoryRoadDeluxe.InaRogue", function()
      return IRD.on and true or nil
    end)
    VRFW.team_dock.on("active_dock", "VictoryRoadDeluxe.InaRogue", function()
      return (IRD.on and IRD.set ~= 0) and IRD.set or nil
    end)
    VRFW.team_dock.on("link_five", "VictoryRoadDeluxe.InaRogue", function(set)
      if not IRD.on or set ~= IRD.set then
        return nil
      end
      local ok, n = pcall(IRD.link5)
      if ok and type(n) == "number" and n > 0 then
        IRD.log("5v5 linked to the 11v11 on show", n)
        return true
      elseif not ok then
        IRD.log("link error", tostring(n))
      end
      return nil
    end)
    VRFW.team_dock.on("type_switching", "VictoryRoadDeluxe.InaRogue", function()
      if IRD.on then
        pcall(IRD.fix_forms)     -- the type switched to is built on a formation of its own kind
      end
    end)
    VRFW.team_dock.on("type_switched", "VictoryRoadDeluxe.InaRogue", function()
      if IRD.on then
        pcall(header)
        IRD.frames = 0           -- the guide line follows the new view at once
        IRD.log("tipo", IRD.pachanga() and "pachanga" or "partido", "starters5", IRD.starters5())
      end
    end)
  end

  local function ask(text, yesno)
    VRFW.menu_input.set(DOCK_MENU, false)
    local yes = false
    if yesno then
      yes = VRFW.question.ask(text)
    else
      VRFW.question.notice(text)
    end
    VRFW.menu_input.set(DOCK_MENU, true)
    return yes
  end

  local function kind_text()
    local k = IRD.kind
    return IRD.tx(k == 1 and TM.K5 or k == 3 and TM.KBOSS or k == 7 and TM.KELITE or TM.K11)
  end

  -- the team can play the reserved match? nil = yes, else the reason
  local function problem()
    relink("before the match")
    IRD.points()
    if IRD.foreign > 0 then
      return IRD.tx(TM.FOREIGN, IRD.foreign)
    end
    if IRD.kind == 1 then
      local n = IRD.starters5()
      if n < 5 then
        return IRD.tx(TM.FEW5, n)
      end
    else
      local n = 0
      for pos = 0, 10 do
        if IRD.hdl(pos) ~= 0 then
          n = n + 1
        end
      end
      if n < 11 then
        return IRD.tx(TM.FEW11, n)
      end
    end
    return nil
  end

  -- the dock order goes to the run file (fragments, the Fichaje bench slot and the album follow the dock)
  local function write_slots()
    for pos = 0, 19 do
      local h = IRD.hdl(pos)
      local e = IRD.entry(h)
      local c = call(IRD.SET_SLOT, pos, e and e.uid or 0, e and h or 0)
      if type(c) == "number" and c ~= 0 then
        IRD.log("RUN_SET_SLOT pos", pos, "code", c)
      end
    end
  end

  -- Reserves the pending match and hands the scene to the engine.
  local function launch()
    write_slots()
    local rule, seed, key, stage, slot = VRFW.host.command(@crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_RUN_RIVAL@, -1)
    if type(rule) == "string" and rule ~= "" then
      local built, team, _, _, why = VRFW.host.command(@crc:CMND_VRFW_RANDOM_TEAM_BUILD@, rule, seed, key, stage, slot)
      IRD.log("random rival", rule, "->", tostring(built), tostring(team), tostring(why))
    end
    for _, f in ipairs({M.RESULT, M.GF, M.GA, M.PROBE}) do
      call(IRD.SET_BYTE, f, 0)
    end
    call(IRD.SET_BYTE, M.STATE, 2)
    if type(VRFW.friendly_match) ~= "table" then
      IRD.log("match: no pachanga engine (graft pachanga_core missing)")
      ask(IRD.tx(TM.FAIL), false)
      return
    end
    local ok = VRFW.friendly_match.start(IRD.kind == 1 and "inarogue_5v5" or "inarogue_11v11", {
      game = IRD.game, difficulty = IRD.diff, stadium = IRD.stadium, set = IRD.set,
      on_reserved = function()
        IRD.launched = true
        IRD.log("match: reserved, closing the dock, the engine starts the match")
      end,
      on_failed = function()
        call(IRD.SET_BYTE, IRD.F_DOCK, 10 + IRD.why)
        call(IRD.SET_BYTE, M.STATE, 1)
      end,
    })
    IRD.log("match: pachanga", tostring(IRD.game), tostring(IRD.stadium), tostring(IRD.diff), "->", tostring(ok))
    if not ok then
      ask(IRD.tx(TM.FAIL), false)
    end
  end

  local function autoplay()
    local why = problem()
    if why ~= nil then
      IRD.log("auto launch refused:", why, "- the pre-match dock instead")
      IRD.why = 3
      funcLuaCommand(M.FADE, 0, 0.3)
      ask(why, false)
      return
    end
    IRD.log("auto launch: «Empezar partido» of the VS preview")
    launch()
  end

  local function prematch()
    if ask(IRD.tx(TM.ASK, kind_text(), IRD.rival or "?", IRD.level or 0), true) then
      local why = problem()
      if why ~= nil then
        IRD.log("match refused:", why)
        ask(why, false)
        return
      end
      launch()
      return
    end
    IRD.leaving = true
    FuncOnBack()
  end

  -- OnInit (the framework's table exists by then).
  local function owns_dock()
    if not IRD.checked then
      IRD.check()
    end
    return IRD.on
  end

  IRD.wrap("OnInit", function(orig)
    return function(...)
      answer_friendly_dock()
      if type(VRFW.team_dock) == "table" then
        VRFW.team_dock.claim("VictoryRoadDeluxe.InaRogue", owns_dock)
      end
      if IRD.check() then
        local p = call(IRD.GET_BYTE, IRD.F_DOCK)
        IRD.after = p == PLAYED
        if IRD.after then
          funcLuaCommand(M.FADE, 1, 0)
          IRD.log("after the match: back to the title")
        else
          IRD.seen()
        end
        if not IRD.after then
          local okF, nf = pcall(IRD.fix_forms)
          if not okF then
            IRD.log("formation fix error", tostring(nf))
          end
          local ok, n = pcall(IRD.link5)
          IRD.log("open: 5v5 linked to the 11v11", ok and tostring(n) or ("error " .. tostring(n)))
        end
        if (IRD.why == 3 or IRD.why == 5) and not IRD.after then
          local stage, _, kind, _, _, game, diff, stadium, level, rival = call(IRD.RESUME)
          IRD.kind, IRD.game, IRD.diff, IRD.stadium = kind or 0, game or 0, diff or 0, stadium or 0
          IRD.level, IRD.rival = level or 0, type(rival) == "string" and rival or "?"
          IRD.log("pre-match dock: stage", tostring(stage), "kind", IRD.kind, "game", tostring(game), "rival", IRD.rival)
          if stage ~= 3 or type(game) ~= "number" or game == 0 then
            IRD.why = 2
          else
            if IRD.kind == 1 then
              funcLuaCommand(3860611758, KEY_KIND, 0, 1, 1)   -- the retail OnInit opens the 5v5 view (n10 = 1)
            end
            if IRD.why == 5 then
              IRD.auto = true
              IRD.faded = true
              funcLuaCommand(M.FADE, 1, 0)
            end
          end
        end
      end
      local r = table.pack(orig(...))
      if IRD.on then
        header()
      end
      return table.unpack(r, 1, r.n)
    end
  end)

  IRD.wrap("OnFunction", function(orig)
    return function(a1, a2, ...)
      if IRD.on and (BLOCKED[a1] or IRD.co ~= nil or IRD.after) then
        funcLuaCommand(IRD.SE, IRD.SE_NG)
        return
      end
      return orig(a1, a2, ...)
    end
  end)

  IRD.wrap("StartMoveTeamDock", function(orig)
    return function(...)
      if IRD.on then
        return
      end
      return orig(...)
    end
  end)

  -- The button guide is shown without "Cambio de plantilla de equipo" (L1/R1) and "Establecer como equipo activo" (FUNC3).
  IRD.wrap("SetupButtonGuideText", function(orig)
    return function(...)
      if not IRD.on then
        return orig(...)
      end
      local held = nil   -- the guide's columns, sent once its input commands are known
      local function keep_columns(nxt, cmd, ...)
        if held ~= nil then
          return nxt(cmd, ...)
        end
        held = {send = nxt, args = table.pack(cmd, ...)}
      end
      local function drop_inputs(nxt, cmd, ...)
        if held == nil then
          return nxt(cmd, ...)
        end
        local a = table.pack(cmd, ...)
        local inputs = a[4]
        if type(inputs) == "table" then
          local drop = {}
          for i, c in ipairs(inputs) do
            drop[i] = L1R1[c] == true
          end
          local function keep(list)
            if type(list) ~= "table" then
              return list
            end
            local out = {}
            for i, v in ipairs(list) do
              if not drop[i] then
                out[#out + 1] = v
              end
            end
            return out
          end
          for k = 4, 8 do
            held.args[k] = keep(held.args[k])
          end
          a[4] = keep(inputs)
        end
        local h = held
        held = nil
        h.send(table.unpack(h.args, 1, h.args.n))
        return nxt(table.unpack(a, 1, a.n))
      end
      local overrides = {menu = {[VRFW.commands.GUIDE_TEXTS] = keep_columns, [VRFW.commands.GUIDE_KEYS] = drop_inputs}}
      local r = table.pack(pcall(VRFW.host.with_commands, overrides, orig, ...))
      if held ~= nil then
        held.send(table.unpack(held.args, 1, held.args.n))   -- the input commands never came: the columns go out unchanged
      end
      if not r[1] then
        IRD.log("button guide error", tostring(r[2]))
        return
      end
      return table.unpack(r, 2, r.n)
    end
  end)

  IRD.wrap("OnBack", function(orig)
    return function(a1, ...)
      if IRD.on and not (a1 == @crc:team01_03_attach_formation@ and IsChangeMemberMode()) then
        if IRD.co ~= nil or IRD.launched then
          return 1
        end
        IRD.log("back", IRD.text)
        return FuncOnBack()
      end
      return orig(a1, ...)
    end
  end)

  IRD.wrap("FuncOnBack", function(orig)
    return function(...)
      if IRD.on and (IRD.why == 3 or IRD.why == 5) and not IRD.after and not IRD.leaving then
        if IRD.co == nil and not IRD.launched then
          IRD.co = coroutine.create(prematch)
        end
        return 1
      end
      return orig(...)
    end
  end)

  IRD.wrap("SwapHeaderTextBack", function(orig)
    return function(...)
      local r = table.pack(orig(...))
      if IRD.on then
        header()
      end
      return table.unpack(r, 1, r.n)
    end
  end)

  -- Writes the guide line with the counters while the dock list has the focus (the cards and tactics keep their retail help).
  -- frame-calls: loop left: the blank guide line is written again every 10 frames while the dock is at the top (the retail writes of that line are not hooked yet), and IsTeamDockTop / IsSubMenuBusy are asked each frame; the fade, the autoplay and the back run once
  IRD.wrap("Step", function(orig)
    return function(...)
      local r = table.pack(orig(...))
      if IRD.on then
        IRD.frames = IRD.frames + 1
        if IRD.co ~= nil then
          local ok, err = coroutine.resume(IRD.co)
          if not ok then
            IRD.log("pre-match error", tostring(err))
            IRD.co = nil
            VRFW.menu_input.set(DOCK_MENU, true)
          elseif coroutine.status(IRD.co) == "dead" then
            IRD.co = nil
          end
        end
        -- Once the dock is open, the black goes away (a no-op when nothing is black).
        if not IRD.faded and not IRD.auto and not IRD.after and IRD.co == nil and IRD.frames >= 8 then
          IRD.faded = true
          funcLuaCommand(M.FADE, 0, 0.3)
        end
        if IRD.auto and IRD.co == nil and not IRD.launched and IRD.frames > 20 then
          IRD.auto = false
          funcLuaCommand(M.FADE, 1, 0)
          IRD.co = coroutine.create(autoplay)
        end
        if IRD.after then
          if not IRD.backing and IRD.frames > 45 then
            IRD.backing = true
            IRD.leaving = true
            FuncOnBack()
          end
        else
          local at_top = IRD.co == nil and (type(IsTeamDockTop) ~= "function" or IsTeamDockTop())
              and not (type(IsSubMenuBusy) == "function" and IsSubMenuBusy())
          if at_top and IRD.was_top == false then
            local okF, nf = pcall(IRD.fix_forms)
            if okF and type(nf) == "number" and nf > 0 and (FootballReforged ~= nil and type(FootballReforged.friendly_dock) == "table")
                and type(FootballReforged.friendly_dock.refresh_all) == "function" then
              pcall(FootballReforged.friendly_dock.refresh_all)       -- the pitch on screen follows the fixed formation
              if IRD.pachanga() and type(FootballReforged.friendly_dock.hide_ts) == "function" then
                pcall(FootballReforged.friendly_dock.hide_ts)
              end
            end
            relink("after a sub-menu")
            IRD.frames = 0                   -- the guide line counters follow at once
          end
          IRD.was_top = at_top
          -- A blank is written so the retail line does not show either.
          IRD.text = " "
          if IRD.frames % 10 == 1 and IRD.text ~= "" and IRD.co == nil then
            local top = type(IsTeamDockTop) ~= "function" or IsTeamDockTop()
            if top and not (type(IsSubMenuBusy) == "function" and IsSubMenuBusy()) then
              VRFW.host.menu_command(IRD.TEXT, GUIDE_LINE, GUIDE_NODE, IRD.text, 0)
            end
          end
        end
      end
      return table.unpack(r, 1, r.n)
    end
  end)
end
-- ===== EVT inarogue dock END =====
