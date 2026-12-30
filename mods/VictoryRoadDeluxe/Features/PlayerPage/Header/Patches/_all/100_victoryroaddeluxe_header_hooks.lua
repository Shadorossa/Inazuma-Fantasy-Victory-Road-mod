-- lua_patch.scope: wraps UpdateCharaStatusPlateInfoByCharaStHdl

-- The one-row player header's hooks (100_victoryroaddeluxe_header.lua is its library, loaded at the first call): in a VM
-- whose script fills the status plate, the game's fill, its layer callbacks and its frame step call the header.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
if type(rawget(_ENV, "UpdateCharaStatusPlateInfoByCharaStHdl")) == "function" then
  VRFW.host.wrap("UpdateCharaStatusPlateInfoByCharaStHdl", function(game_plate)
    return function(...)
      return VictoryRoadDeluxe.header.plate(game_plate, ...)
    end
  end, {id = "VictoryRoadDeluxe.header_plate"})
  for _, point in ipairs({"OnSetupLayer", "OnOpenLayer"}) do
    local original = rawget(_ENV, point)
    if type(original) == "function" then
      _ENV[point] = VRFW.host.record_wrapper(function(layer, inst, ...)
        pcall(VictoryRoadDeluxe.header.opened, layer, inst)
        return original(layer, inst, ...)
      end, original)
    end
  end
  -- The pieces' layers declared before the screen sets them up, from the start of OnInit: the pieces are the host's
  -- [[entry]] rows, which only the engine's commands list, and those answer inside callbacks only (at this file's
  -- load funcLuaCommand does not exist yet: owner log 2026-12-04, «attempt to call (a nil value)» on every screen).
  -- Through the OnInit wrap, not a host point: the story team dock's scripts (team_dock_menu_rpg_battle /
  -- _soccer_battle) have no framework host, and there the energy plate's copies kept the game's look (owner 2026-12-10).
  VRFW.host.install_at_init(function()
    pcall(VictoryRoadDeluxe.header.declare)
  end)
  local host = VRFW.host
  local script = type(VRFW.patch) == "table" and VRFW.patch.script or nil
  local stem = type(script) == "string" and script:gsub("_%d+%.%d+%.%d+[%.%d]*$", "") or nil
  if type(stem) == "string" and type(host) == "table" and type(host.on) == "function" then
    for _, point in ipairs({"OnSetupLayer", "OnOpenLayer"}) do
      pcall(host.on, stem, point, {hosted_only = true, id = "VictoryRoadDeluxe.header_title_" .. point, phase = "before",
        fn = function(layer, inst)
          pcall(VictoryRoadDeluxe.header.opened, layer, inst)
        end})
    end
  end

  -- The header's step after the game's frame step, the step's results passed on (no table per frame).
  local function then_header_step(...)
    pcall(VictoryRoadDeluxe.header.step)
    return ...
  end
  -- One per-frame entry runs it: the game's PostStep (made when the script has no frame step at all), else its Step. A
  -- script with both ran the header twice a frame (owner log 2026-11-29: 100_pe_plate.lua's step twice the PostStep rate).
  local hasStep = type(rawget(_ENV, "Step")) == "function"
  local prevPostStep = rawget(_ENV, "PostStep") or false
  if type(prevPostStep) == "function" or not hasStep then
    local function post_step(...)
      if type(prevPostStep) == "function" then
        return then_header_step(prevPostStep(...))
      end
      return then_header_step()
    end
    -- the host sees its hook points still run under this wrapper
    PostStep = VRFW.host.record_wrapper(post_step, prevPostStep)
  else
    VRFW.host.wrap("Step", function(game_step)
      return function(...)
        return then_header_step(game_step(...))
      end
    end, {id = "VictoryRoadDeluxe.header_step"})
  end
end
