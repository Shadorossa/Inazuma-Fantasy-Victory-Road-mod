-- Victory Road Deluxe points HUD: the retail hyper gauge hidden while the PEG, SP and PE pools all run.
-- An include patch runs at the including menu's INCLUDE call, before that menu's patch files: VRFW.host and
-- VRFW.commands do not exist yet there, so the wraps are queued (library/vrfw_early_wrap.lua) and the command ids are
-- read when a gauge updates. Once the points script names the layers, each is kept hidden by the framework's
-- KeepLayerHidden (every show request, layer open and set-up of the match), not only after the two gauge updates.
--@lib vrfw_block_helpers.lua#HiddenLayer
local pack, unpack = table.pack, table.unpack
@EARLY_WRAP@

-- VRFW.commands.<name>, looked up at call time.
local Cmd = setmetatable({}, {
  __index = function(_, name)
    return VRFW.commands[name]
  end,
})

-- The layers the points script names, asked until it answers (a busy script answers nothing for that frame). Shared
-- with the kizuna plate move of this graft (kizuna_under_tension.lua) in the same menu state.
VictoryRoadDeluxe = VictoryRoadDeluxe or {}
local Hidden = { answered = false, asks = 0, max_asks = 600, layers = {}, set = {}, keepers = {}, fallback_instances = 2 }
VictoryRoadDeluxe.points_hud_hidden = Hidden

--- Asks the points script once per call until it answers; true once the answer named layers to hide.
function Hidden.ask()
  if Hidden.answered or Hidden.asks >= Hidden.max_asks then
    return Hidden.answered and #Hidden.layers > 0
  end
  Hidden.asks = Hidden.asks + 1
  local answer = pack(VRFW.host.command(Cmd.VICTORYROADDELUXE_POINTS_HUD_HIDDEN_LAYERS))
  if answer[1] == nil then
    return false
  end
  Hidden.answered = true
  if answer[1] ~= true then
    return false
  end
  for index = 2, answer.n do
    if type(answer[index]) == "number" then
      local layer = VRFW.ids.unsigned(answer[index]) -- as the menu commands see it
      Hidden.layers[#Hidden.layers + 1] = layer
      Hidden.set[layer] = true
      Hidden.keep(layer)
    end
  end
  if #Hidden.layers > 0 then
    VRFW.logger.new("VictoryRoadDeluxe points hyper gauge:")("kept hidden", #Hidden.layers, "layer(s)")
  end
  return #Hidden.layers > 0
end

--- Keeps every instance of `layer` hidden for the rest of the match menu (the framework's KeepLayerHidden).
function Hidden.keep(layer)
  local count = VRFW.host.menu_command(Cmd.GET_CREATE_LAYER_NUM, layer)
  if type(count) ~= "number" or count < 1 then
    count = Hidden.fallback_instances
  end
  local instances = {}
  for instance = 0, count - 1 do
    instances[#instances + 1] = instance
  end
  Hidden.keepers[#Hidden.keepers + 1] = KeepLayerHidden("VictoryRoadDeluxe.points_hyper_gauge." .. layer, layer, { instances = instances })
  Hidden.kept[#Hidden.kept + 1] = { layer = layer, instances = instances }
end
Hidden.kept = {}

-- [debug] hyper_gauge_probe (docs/framework/debug-flags.md): before each re-hide, every kept instance is read
-- (CMND_IS_LAYER_VISIBLE). A kept instance read shown was shown again since the last re-hide by no show request (the
-- framework's hook turns those into hides): the engine's own show, or a menu animation. Logged: the first PROBE_LINES
-- such reads, then one sum per PROBE_EVERY re-hides (none read shown = the per-update re-hide is not needed).
local PROBE_LINES, PROBE_EVERY = 20, 3600
local probe = nil -- { hides, shown, lines, since } while the switch is on; false when off

local function probe_read(who)
  if probe == nil then
    local ok, on = pcall(funcLuaCommand, VRFW.commands.VRFW_DEBUG_SWITCH, "hyper_gauge_probe")
    probe = ok and on == true and { hides = 0, shown = 0, lines = 0, since = 0 } or false
  end
  if probe == false or #Hidden.kept == 0 then
    return
  end
  probe.hides = probe.hides + 1
  local log = VRFW.logger.new("VictoryRoadDeluxe hyper gauge probe:")
  for _, kept in ipairs(Hidden.kept) do
    if VRFW.host.menu_command(Cmd.IS_OPEN_LAYER, kept.layer) == true then
      for _, instance in ipairs(kept.instances) do
        if VRFW.host.menu_command(Cmd.IS_LAYER_VISIBLE, kept.layer, instance) == true then
          probe.shown = probe.shown + 1
          if probe.lines < PROBE_LINES then
            probe.lines = probe.lines + 1
            log("layer", kept.layer, "instance", instance, "read SHOWN before re-hide #" .. probe.hides, "(" .. who .. ")",
              "with no show request through the hook since the last re-hide")
          end
        end
      end
    end
  end
  if probe.hides - probe.since >= PROBE_EVERY then
    log(probe.hides - probe.since, "re-hides,", probe.shown, "kept instance(s) read shown before them")
    probe.since, probe.shown = probe.hides, 0
  end
end

-- Hides the named layers again after the retail update drew them (the frames the engine re-shows them natively).
local function hide_gauge(who)
  Hidden.ask()
  probe_read(who)
  for _, apply in ipairs(Hidden.keepers) do
    apply()
  end
end

-- Wraps a retail gauge update so the gauge is hidden right after it.
local function hiding_after(retail_update, who)
  return function(...)
    local result = pack(retail_update(...))
    hide_gauge(who)
    return unpack(result, 1, result.n)
  end
end

wrap_when_hosted("UpdateHyperdimensionalPowerGauge", function(retail_update)
  return hiding_after(retail_update, "own gauge update")
end, { id = "victoryroaddeluxe_points_hyper_gauge.own" })
wrap_when_hosted("UpdateEnemyHyperdimensionalPowerGauge", function(retail_update)
  return hiding_after(retail_update, "rival gauge update")
end, { id = "victoryroaddeluxe_points_hyper_gauge.rival" })
