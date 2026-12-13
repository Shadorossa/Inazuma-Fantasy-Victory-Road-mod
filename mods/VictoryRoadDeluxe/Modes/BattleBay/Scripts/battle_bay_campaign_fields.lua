-- vrfw: budget = 5000000, memory_kb = 65536, allow = ["save"], after = "battle_bay_run_settings.lua"
-- The Campaign's special-conditions fields, their order kept in the save slot
-- Victory Road Deluxe, Battle Bay part: the Campaign's seven matches are played on special-conditions fields, the maps of the
-- game's stadium gimmick table. The order is drawn once per Campaign and kept in the save slot, so a retried or reloaded
-- match keeps its field.
local Grid = require "lib/battle_bay/grid"
local Block = require "lib/battle_bay/campaign_block"

local info, warn = VRFW.logger("VictoryRoadDeluxe.BattleBayCampaignFields")

local DOCUMENT = "battle_bay_campaign_fields.json"
local DOCUMENT_VERSION = 1
-- A request whose ExplicitTeams byte is this names both teams itself.
local EXPLICIT_TEAMS = 1
-- A fixed seed for the field order (0 = a new draw per Campaign).
local SEED = VRFW.config("campaign.seed", 0)

local STORE = VRFW.save.doc.new(DOCUMENT, {
  aside = false,
  log = "Battle Bay campaign fields",
  version = DOCUMENT_VERSION,
  default = function() return nil end,
  decode = function(document)
    if type(document.order) ~= "table" then
      return nil, "no field order"
    end
    return document
  end,
})

local FIELDS = nil

-- The special-conditions fields (VRFW.stadiums.gimmick_maps), read once.
local function fields()
  if FIELDS == nil then
    local maps, why = VRFW.stadiums.gimmick_maps()
    if why then
      warn(why .. ": the Campaign keeps the rivals' stadiums")
    else
      info(string.format("%d special-conditions fields for the Campaign", #maps))
    end
    FIELDS = maps
  end
  return FIELDS
end

-- True while a Decide of the free match grid runs: its request is never the Campaign's.
local free_grid_decide = false

VRFW.on("hook:BattleBayDecide", function(ev)
  free_grid_decide = not Grid.is_campaign(ev.args[1])
  return nil
end)

VRFW.on("hook:BattleBayDecide:post", function()
  free_grid_decide = false
  return nil
end)

-- The Campaign's fields when `request` asks for the Campaign's next match; nil for any other match.
local function campaign_block_of(request)
  local view = VRFW.memory.struct("BattleBayMatchRequest", request)
  if free_grid_decide or not view or view.ExplicitTeams ~= EXPLICIT_TEAMS then
    return nil
  end
  local block = Block.read()
  if not Block.alive(block) or Block.lent() then
    return nil
  end
  local index = block.index
  if type(index) ~= "number" or index >= Block.RIVALS then
    return nil
  end
  local rival = view.RivalTeam
  if rival == nil or VRFW.ids.unsigned(rival) ~= VRFW.ids.unsigned(block.rivals[index + 1] or 0) then
    return nil
  end
  if VRFW.ids.unsigned(view.PlayerTeam or 0) ~= VRFW.ids.unsigned(block.player or 0) then
    return nil
  end
  return block
end

-- Whether the kept `document` belongs to the Campaign in `block`.
local function belongs_to_run(document, block)
  return document ~= nil and #document.order > 0 and VRFW.ids.unsigned(document.player or 0) == VRFW.ids.unsigned(block.player or 0)
    and VRFW.ids.unsigned(document.first_rival or 0) == VRFW.ids.unsigned(block.rivals[1] or 0) and document.clears == block.clears
end

local draws = 0

-- The gimmick fields in a new order for the Campaign in `block`.
local function shuffled_fields(request, block)
  draws = draws + 1
  local words = { SEED ~= 0 and SEED or request, SEED ~= 0 and 0 or draws, VRFW.ids.unsigned(block.player or 0),
    VRFW.ids.unsigned(block.rivals[1] or 0) }
  if SEED == 0 then
    words[#words + 1] = VRFW.now_ms()
  end
  local order = {}
  for position, map in ipairs(fields()) do
    order[position] = map
  end
  VRFW.random("VictoryRoadDeluxe.BattleBayCampaignFields", words):shuffle(order)
  return order
end

-- The Campaign's field order: drawn once per Campaign and kept in the slot.
local function run_order(request, block)
  local slot = Block.slot()
  local document = STORE:load(slot)
  if belongs_to_run(document, block) then
    return document.order
  end
  document = { version = DOCUMENT_VERSION, player = VRFW.ids.unsigned(block.player or 0),
    first_rival = VRFW.ids.unsigned(block.rivals[1] or 0), clears = block.clears, order = shuffled_fields(request, block) }
  local written, why = STORE:write(document, slot, true)
  if not written then
    warn(DOCUMENT .. " not written (" .. tostring(why) .. "): a reload of this Campaign draws its fields again")
  end
  return document.order
end

VRFW.on("match:start_request", function(ev)
  local request = ev.args and ev.args[2]
  if type(request) ~= "number" or not VRFW.memory.readable(request) then
    return nil
  end
  -- the gimmick table is read only for a Campaign match, not on every match request
  local block = campaign_block_of(request)
  if not block or #fields() == 0 then
    return nil
  end
  local order = run_order(request, block)
  local stadium = VRFW.ids.unsigned(order[block.index % #order + 1])
  local view = VRFW.memory.struct("BattleBayMatchRequest", request)
  if view and pcall(function() view.Stadium = stadium end) then
    info(string.format("match %d: field %s", block.index + 1, VRFW.ids.hex_text(stadium)))
  else
    warn(string.format("match %d: field %s NOT written: the rival's own stadium", block.index + 1, VRFW.ids.hex_text(stadium)))
  end
  return nil
end)
