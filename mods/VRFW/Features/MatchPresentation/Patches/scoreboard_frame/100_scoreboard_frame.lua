--- Internal: what the match HUD sends on a frame where nothing it shows changed (soccer_constant_menu, soccer_battle_constant_menu).
VRFW.scoreboard_frame = type(VRFW.scoreboard_frame) == "table" and VRFW.scoreboard_frame or {}
do
  local F = VRFW.scoreboard_frame
  -- Retail soccer_constant_menu_inc writes the clock's minute and second on every call of the engine (each frame), the
  -- two goalkeepers' life gauges and the two spectator texts (hidden offline) on every Step, and asks three closed
  -- button guides whether they are open. Here each is sent only when it changed, and always again after a callback of a
  -- layer of the menu (set up, opened, closed: the setup writes its own values). The mission phases compare before
  -- they write in retail and stay as they are.
  local TEAM_INFO = VRFW.commands.GET_SOCCER_TEAM_INFO
  local LIFE_OWN, LIFE_RIVAL = 3, 4     -- fields of TEAM_INFO -> ok, the goalkeeper's life share
  local SPECTATED = 3959907440          -- () -> true in an online match with spectators (retail UpdateObserverNameLayerVisible)
  local FEATURE = "VRFW.scoreboard_frame"
  local here = VRFW.host.script()
  local WATCH = VRFW.crc32(FEATURE .. ":" .. tostring(here))
  local log = VRFW.logger.new("VRFW scoreboard frame")

  local watching = false                  -- the loader keeps this menu's questions
  local due = true                        -- the next Step sends everything whatever the answers
  local run = true                        -- this frame sends everything
  local pass = 0                          -- counts the frames that send everything
  local spectated = true                  -- the spectator functions run every frame, as in retail
  local blinking = {}                     -- [own side] = that life gauge blinks: retail counts its time down each frame
  local minute, second, mission = nil, nil, nil   -- the clock last sent, and whether the mission gauge took it
  local closed, opening = {}, {}          -- [guide layer] = known closed / its opening not seen yet

  local function forget_clock()
    minute = nil
  end

  --- VRFW.scoreboard_frame.guide_open(layer): true when button guide `layer` of the match HUD is open (instance 0). A closed guide is asked about again only after a callback of its layer. Call only from Step or another callback.
  function F.guide_open(layer)
    if closed[layer] then
      return false
    end
    local open = VRFW.host.menu_command(VRFW.commands.IS_OPEN_LAYER, layer, 0) == true
    if open then
      opening[layer] = nil
    elseif F.hooked and not opening[layer] then
      closed[layer] = true
    end
    return open
  end

  -- Wraps global `name`; a missing one keeps the retail behaviour of what depends on it, logged.
  local function wrap(name, fn, opts)
    local ok, why = VRFW.host.wrap_once(name, FEATURE, fn, opts)
    if not ok then
      log("no " .. name .. " wrap in " .. tostring(here) .. " (" .. tostring(why) .. "): its part is sent on every frame")
    end
    return ok
  end

  -- Every layer callback, before the menu's own: what the callback writes must not be taken for already sent.
  local function hook_callbacks()
    local all = true
    for _, point in ipairs({ "OnSetupLayer", "OnOpenLayer", "OnCloseLayer" }) do
      all = wrap(point, function(previous, layer, ...)
        due = true
        forget_clock()
        if layer ~= nil then
          closed[layer] = nil
          opening[layer] = point == "OnOpenLayer" or nil
        end
        return previous(layer, ...)
      end, { create = true }) and all
    end
    return all
  end

  local function gate_clock()
    -- retail writes nothing while the extended V-goal clock shows: the time it dropped is no time sent
    if not wrap("CloseExtendedVGoal", function(previous, ...)
      forget_clock()
      return previous(...)
    end) then
      return
    end
    wrap("SetGameTime", function(previous, m, s, ...)
      local on_mission = IsActiveMissionPhase()
      if m == minute and s == second and on_mission == mission and m ~= nil then
        return
      end
      minute, second, mission = m, s, on_mission
      return previous(m, s, ...)
    end)
  end

  -- Asked once a frame, by the first of the gated functions StepSoccerConstantMenu calls.
  local function ask()
    -- frame-calls: one command in place of the retail questions; asked on a due frame too, so the next frame is
    -- compared with what this one sends
    local changed = not watching or VRFW.host.command(VRFW.commands.VRFW_ANSWERS_CHANGED, WATCH) ~= false
    run = changed or due
    due = false
    if run then
      pass = pass + 1
    end
    if changed then
      spectated = not watching or VRFW.host.command(SPECTATED) == true
    end
  end

  -- The goalkeepers' life. UpdateScoreboardKeeperHp is also the frame step of VRFW.hud_frame, whose subscribers run on
  -- every frame: the game's own function under them is the one left out.
  local function gate_life()
    local frame = VRFW.hud_frame
    local under = frame ~= nil and type(frame.game) == "function"
    local retail = under and frame.game or UpdateScoreboardKeeperHp
    if type(retail) ~= "function" then
      log("no UpdateScoreboardKeeperHp in " .. tostring(here) .. ": nothing is left out")
      return false
    end
    if not wrap("PlayScoreboardKeeperHpBlink", function(previous, own, ...)
      blinking[own and true or false] = true
      return previous(own, ...)
    end) or not wrap("StopScoreboardKeeperHpBlink", function(previous, own, ...)
      blinking[own and true or false] = nil
      return previous(own, ...)
    end) then
      return false
    end
    local function gated(...)
      ask()
      if run or next(blinking) ~= nil then
        return retail(...)
      end
    end
    if under then
      frame.game = gated
    else
      UpdateScoreboardKeeperHp = gated
    end
    return true
  end

  -- The spectators' names and texts: hidden once offline, retail's every frame in a match with spectators. Retail
  -- calls neither at the match's end or after a network error, so each keeps the pass it last ran in.
  local function gate_spectators()
    wrap("UpdateObserverNameLayerVisible", function(previous, ...)
      if spectated then
        return previous(...)           -- offline it only asks whether there are spectators
      end
    end)
    local sent = {}                    -- [text instance] = the pass its text was last hidden in
    wrap("UpdateTextObserverUserId", function(previous, layer, instance, ...)
      if due or spectated or sent[instance] ~= pass then
        sent[instance] = pass
        return previous(layer, instance, ...)
      end
    end)
  end

  -- The button guides at the bottom (retire, away kick, end of match): a closed one has no place to set.
  local function gate_guides()
    wrap("GetStampInputButtonGuidePos", function(previous, layer, instance, ...)
      if instance == 0 and not F.guide_open(layer) then
        return false, 0
      end
      return previous(layer, instance, ...)
    end)
  end

  if not F.wrapped then
    --- Internal: true once this script tried to wrap the match HUD's functions.
    F.wrapped = true
    --- Internal: true when every layer callback is seen, so a kept answer cannot outlive a layer's change.
    F.hooked = hook_callbacks()
    if F.hooked then
      gate_clock()
      gate_guides()
      if gate_life() then
        gate_spectators()
        wrap("OnInit", function(previous, ...)
          previous(...)
          due = true
          -- a refused list is logged by the loader with its reason; everything is then sent on every frame
          watching = VRFW.host.command(VRFW.commands.VRFW_ANSWERS_WATCH, WATCH,
            TEAM_INFO .. " " .. LIFE_OWN .. "\n" .. TEAM_INFO .. " " .. LIFE_RIVAL .. "\n" .. SPECTATED) == true
        end)
      end
    end
  end
end
