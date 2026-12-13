-- Victory Road Deluxe points HUD: the retail hyper gauge hidden while the PEG, SP and PE pools all run.
-- An include patch runs at the including menu's INCLUDE call, before that menu's patch files: VRFW.host and
-- VRFW.commands do not exist yet there, so the wraps are queued (library/vrfw_early_wrap.lua) and the command ids are
-- read when a gauge updates. Once the points script names the layers, each is hidden once and kept hidden by the
-- framework's KeepLayerHidden (every show request, layer open and set-up of the match).
--@lib vrfw_block_helpers.lua#HiddenLayer
local pack, unpack = table.pack, table.unpack
@EARLY_WRAP@

-- VRFW.commands.<name>, looked up at call time.
local Cmd = setmetatable({}, {
  __index = function(_, name)
    return VRFW.commands[name]
  end,
})

-- The layers the points script names on its HUD parts feed (VictoryRoadDeluxe.points_hud_parts: PEG, SP and PE on,
-- then the crc of every layer to keep hidden; Scripts/spirit_pools.lua), sent once per match. Shared with the kizuna
-- plate move of this graft (kizuna_under_tension.lua) in the same menu state.
VictoryRoadDeluxe = VictoryRoadDeluxe or {}
local Hidden = { listened = false, heard = false, layers = {}, set = {}, pending = {}, keepers = {} }
VictoryRoadDeluxe.points_hud_hidden = Hidden
local PARTS_FEED, PARTS = "VictoryRoadDeluxe.points_hud_parts", 3 -- the parts' on flags come before the layers
local function log(...) -- VRFW is not there yet at this include's load
  Hidden.logger = Hidden.logger or VRFW.logger.new("VictoryRoadDeluxe points hyper gauge:")
  Hidden.logger(...)
end

-- The feed's delivery: its layers are kept hidden from the next ask (the parts do not change in a match; an empty
-- delivery is the match end).
function Hidden.heard_parts(...)
  local list = { ... }
  if Hidden.heard or #list == 0 then
    return
  end
  Hidden.heard = true
  for index = PARTS + 1, #list do
    if type(list[index]) == "number" then
      local layer = VRFW.ids.unsigned(list[index]) -- as the menu commands see it
      Hidden.layers[#Hidden.layers + 1] = layer
      Hidden.set[layer] = true
      Hidden.pending[#Hidden.pending + 1] = layer
    end
  end
end

--- Keeps every instance of `layer` hidden for the rest of the match menu (the framework's KeepLayerHidden); false while
--- the layer has no instance yet.
function Hidden.keep(layer)
  local count = VRFW.host.menu_command(Cmd.GET_CREATE_LAYER_NUM, layer)
  if type(count) ~= "number" or count < 1 then
    return false
  end
  local instances = {}
  for instance = 0, count - 1 do
    instances[#instances + 1] = instance
  end
  Hidden.keepers[#Hidden.keepers + 1] = KeepLayerHidden("VictoryRoadDeluxe.points_hyper_gauge." .. layer, layer, { instances = instances })
  return true
end

--- Keeps hidden the heard layers that have their instances now; the others wait for the next ask.
function Hidden.keep_pending()
  local left = {}
  for _, layer in ipairs(Hidden.pending) do
    if not Hidden.keep(layer) then
      left[#left + 1] = layer
    end
  end
  if #left == #Hidden.pending then
    return
  end
  log("kept hidden", #Hidden.pending - #left, "layer(s)")
  Hidden.pending = left
  -- the layers the retail set-up showed before the keepers existed: hidden once here
  for _, apply in ipairs(Hidden.keepers) do
    apply()
  end
end

--- Subscribes this menu state to the parts feed once and keeps the heard layers hidden once each has its instances;
--- true once the feed named layers to hide.
function Hidden.ask()
  if not Hidden.listened then
    Hidden.listened = true
    if not VRFW.menu_event.listen(PARTS_FEED, "VictoryRoadDeluxe.points_hyper_gauge", Hidden.heard_parts) then
      log("no menu feed reaches this menu: the hyper gauge stays retail")
    end
  end
  if #Hidden.pending > 0 then
    Hidden.keep_pending()
  end
  return #Hidden.layers > 0
end

-- Wraps a retail gauge update so the parts feed is listened to and its layers kept hidden after it (the keepers
-- hide the layers once and turn every later show of them into a hide: no per-update re-hide, none was
-- ever needed: [debug] hyper_gauge_probe, owner log 2026-12-09, 0 shown instances in ~104 000 re-hides).
local function asking_after(retail_update)
  return function(...)
    local result = pack(retail_update(...))
    Hidden.ask()
    return unpack(result, 1, result.n)
  end
end

wrap_when_hosted("UpdateHyperdimensionalPowerGauge", asking_after, { id = "victoryroaddeluxe_points_hyper_gauge.own" })
wrap_when_hosted("UpdateEnemyHyperdimensionalPowerGauge", asking_after, { id = "victoryroaddeluxe_points_hyper_gauge.rival" })
