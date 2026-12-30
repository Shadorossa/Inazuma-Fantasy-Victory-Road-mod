-- lua_patch.scope: every (registers host.on handlers at load)

-- friendly way back (VRFW, match engine friendlies).
do
  local NET = VRFW.commands.VRFW_FRIENDLY_TITLE_NET
  local MENU_BACK = VRFW.commands.VRFW_FRIENDLY_MENU_BACK
  local BACK = VRFW.commands.VRFW_FRIENDLY_BACK
  local GAME_RESET = VRFW.commands.GAME_RESET
  local FADE = VRFW.commands.FADE          -- (on, seconds): screen fade to black
  local TITLE = {title_menu_2 = true, title_main = true}
  local STATE = VRFW.commands.VRFW_FRIENDLY_STATE       -- crc32("CMND_VRFW_FRIENDLY_STATE") -> phase, id, …, return
  local IS_SOCCER = VRFW.commands.IS_SOCCER_MODE
  local PARAM_WAY_BACK_MENU = VRFW.name_ids.vrfw_match_way_back_menu          -- crc32("vrfw_match_way_back_menu"), set by 012_match_start.lua
  local PARAM_WAY_BACK_FRIENDLY = VRFW.name_ids.vrfw_match_way_back_friendly
  local PLAYED, RETURN_MENUS = 3, 3               -- STATE: phase Played, return 3 = menus

  local script = type(VRFW.patch) == "table" and VRFW.patch.script or "?"
  local stem = type(script) == "string" and (script:gsub("_%d+%.%d+%.%d+[%.%d]*$", "")) or "?"
  local checked = false
  local net_co, has_step = nil, false

  local logger
  local function log(...)
    logger = logger or VRFW.logger.new("VRFW friendly_way_back")
    logger(tostring(stem), ...)
  end

  local function way_back_clear()
    for _, k in ipairs({PARAM_WAY_BACK_MENU, PARAM_WAY_BACK_FRIENDLY}) do
      if VRFW.param.has(k) then VRFW.param.clear(k) end
    end
  end

  local function menu_back()
    local ok, go, id, _, mode = pcall(funcLuaCommand, MENU_BACK, stem)
    if not ok or go ~= true then
      return false
    end
    way_back_clear()
    if type(mode) == "number" and mode >= 0 then
      pcall(funcLuaCommand, VRFW.commands.SET_TITLE_MODE, mode)
    end
    local P = VRFW.friendly_match
    if type(P) == "table" and type(P.back) == "function" then
      local info = P.back(3)
      log("friendly " .. tostring(id) .. ": back in its hub, closed (no game reset)", tostring(info and info.closed))
      return true
    end
    local okb, closed, _, _, _, team_swapped = pcall(funcLuaCommand, BACK, 3)
    if okb and closed == true and team_swapped == true then
      local okv, had, vs = pcall(funcLuaCommand, VRFW.commands.VRFW_FRIENDLY_VS, 0)
      if okv and had == true and type(vs) == "number" and vs >= 0 then
        pcall(funcLuaCommand, VRFW.commands.SET_VS_USE_TEAM_SET, vs)
      end
    end
    log("friendly " .. tostring(id) .. ": back in its hub, closed without VRFW.friendly_match (no rewards rolled)",
      tostring(okb and closed))
    return true
  end

  local function title_net()
    if TITLE[stem] then
      return
    end
    local ok, go, id, try = pcall(funcLuaCommand, NET)
    if not ok or go ~= true then
      return
    end
    log("friendly " .. tostring(id) ..
      ": its way back to the title was lost after the match; going to the title now (try " .. tostring(try) .. ")")
    pcall(funcLuaCommand, FADE, 1, 0)                 -- black at once: no frame of the wiped menus
    pcall(funcLuaMenuCommand, VRFW.commands.NEXT_ROOT_MENU, 0)          -- the same calls as the top bar's reset to the title
    pcall(funcLuaCommand, VRFW.commands.SKIP_PRESS_START, true)
    pcall(funcLuaCommand, VRFW.commands.VS_MENU_STATE, false)
    pcall(funcLuaCommand, VRFW.commands.VS_MENU_STATE_2, false)
    pcall(funcLuaCommand, GAME_RESET)
  end

  local function menus_net(where)
    if TITLE[stem] or stem == "?" or not has_step then
      return false
    end
    local target = VRFW.ids.unsigned_or(VRFW.param.get(PARAM_WAY_BACK_MENU), nil)
    if target == nil or target == 0 or target == VRFW.crc32(stem) then
      return false
    end
    local oks, phase, id, _, _, _, _, ret = pcall(funcLuaCommand, STATE)
    if not oks or phase ~= PLAYED or ret ~= RETURN_MENUS or type(id) ~= "string" then
      return false
    end
    if VRFW.ids.unsigned_or(VRFW.param.get(PARAM_WAY_BACK_FRIENDLY), nil) ~= VRFW.crc32(id) then
      return false
    end
    local okm, soccer = pcall(funcLuaCommand, IS_SOCCER)
    if okm and soccer == true then
      return false
    end
    pcall(funcLuaCommand, FADE, 1, 0)                 -- black at once: no frame of the field
    log("friendly " .. id .. ": the match's way back did not reopen its hub " .. tostring(target) ..
      " (this VM opened instead, " .. where .. "): straight reset into it")
    net_co = coroutine.create(function()
      if VRFW.reset.wait_save() then
        log("friendly " .. id .. ": menus net: the save job is over")
      end
      if VRFW.ids.unsigned_or(VRFW.param.get(PARAM_WAY_BACK_MENU), nil) ~= target then
        log("friendly " .. id .. ": menus net: the way back was taken by another menu")
        return
      end
      way_back_clear()
      local how = VRFW.reset.straight({ menu = target, bgm_stop = true, need_carry = true,
        log = function(text) log("menus net: " .. text) end })
      log("friendly " .. id .. ": menus net: " .. tostring(how))
      if how == "refused" then
        log("friendly " .. id .. ": menus net: no kept game, the retail reset to the title instead")
        VRFW.reset.to_title()
      end
    end)
    return true
  end

  local follow_net                                        -- (): the waiting net goes on every frame; defined below

  local function resume()
    if net_co == nil then
      return
    end
    local okr, err = coroutine.resume(net_co)
    if not okr then
      log("menus net: error " .. tostring(err))
    end
    if not okr or coroutine.status(net_co) == "dead" then
      net_co = nil
    end
  end
  local function check(where)
    if checked then
      return
    end
    checked = true
    if not menu_back() then
      title_net()
      if not menus_net(where) then
        net_co = nil
      else
        resume()                                          -- at once: no frame of the field when no save job runs
        follow_net()
      end
    end
  end

  -- Runs `after(name)` after this script's global `name`; answers whether the script has that function. VRFW.host.wrap
  -- and not VRFW.host.on: the scripts the empty field opens (activity_telop_menu, map_menu) have no [[host]] record, and
  -- a handler on a script without a host never runs.
  local function run_after(name, after)
    return VRFW.host.wrap(name, function(previous)
      return function(...)
        local results = table.pack(previous(...))
        after(name)
        return table.unpack(results, 1, results.n)
      end
    end, { stem = stem, id = "VRFW.friendly_way_back." .. name })
  end

  -- The first check of a script with no OnInit, and the next steps of a net that waits for the save job.
  local step_wrapped = false
  local function first_or_resume(name)
    if not checked then
      check("first " .. name)
    end
    resume()
  end

  -- A net that waits for the save job goes on every frame: the field HUD's Step comes from a patch file that runs after
  -- this one, so it is wrapped here, once the net waits.
  follow_net = function()
    if net_co ~= nil and not step_wrapped then
      step_wrapped = run_after("Step", first_or_resume)
      if not step_wrapped then
        log("menus net: no Step in this script: it goes on at the script's next layer call")
      end
    end
  end

  if stem ~= "?" then
    for _, name in ipairs({ "Step", "OnSetupLayer", "OnOpenLayer" }) do
      has_step = has_step or type(rawget(_ENV, name)) == "function"
    end
    local has_init = run_after("OnInit", function() check("OnInit") end)
    if not has_init then
      step_wrapped = run_after("Step", first_or_resume)
      run_after("OnSetupLayer", first_or_resume)
      run_after("OnOpenLayer", first_or_resume)
    end
  end
end
