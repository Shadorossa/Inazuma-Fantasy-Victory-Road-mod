-- vrfw: budget = 5000000, memory_kb = 65536, allow = ["save"], after = "battle_bay_run_settings.lua"
-- The Campaign's special-conditions fields, their order kept in the save slot
-- Victory Road Deluxe, Battle Bay part: the Campaign's seven matches are played on special-conditions fields, the maps of the
-- game's stadium gimmick table. The order is drawn once per Campaign and kept in the save slot, so a retried or reloaded
-- match keeps its field; the document reaches the slot's files with the game's own save, as the Campaign does.
local Block = require "lib/battle_bay/campaign_block"
local Request = require "lib/battle_bay/match_request"

local info, warn = VRFW.logger("VictoryRoadDeluxe.BattleBayCampaignFields")

local DOCUMENT = "battle_bay_campaign_fields.json"
local DOCUMENT_VERSION = 1
-- A fixed seed for the field order (0 = a new draw per Campaign).
local SEED = VRFW.config("campaign.seed", 0)

local STORE = VRFW.save.doc.new(DOCUMENT, {
  aside = false,
  stage = true,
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
  if Block.stamped(document, block) and #document.order > 0 then
    return document.order
  end
  document = Block.stamp({ version = DOCUMENT_VERSION, order = shuffled_fields(request, block) }, block)
  local written, why = STORE:write(document, slot)
  if not written then
    warn(DOCUMENT .. " not written (" .. tostring(why) .. "): a reload of this Campaign draws its fields again")
  end
  return document.order
end

VRFW.on("match:start_request", function(ev)
  local request = ev.args and ev.args[2]
  -- the gimmick table is read only for a Campaign match, not on every match request
  local block = Request.campaign(request)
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
