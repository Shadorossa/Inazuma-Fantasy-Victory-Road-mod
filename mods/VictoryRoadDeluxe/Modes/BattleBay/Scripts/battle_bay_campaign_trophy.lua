-- vrfw: budget = 5000000, memory_kb = 65536, allow = ["flags"], after = "battle_bay_campaign_fields.lua"
-- The champions' celebration after the Campaign's last match (the signal VRFW.trophy)
-- Victory Road Deluxe, Battle Bay part: the champions' celebration of the Campaign. A match that starts with the Campaign at
-- its last match remembers that match's rival; once the result is in, a match against that rival asks for the trophy lift
-- (VRFW.trophy, docs/framework/trophy.md, played only when the player won) with the Campaign's name on the photo's plate.
local Block = require "lib/battle_bay/campaign_block"

local info, warn = VRFW.logger("VictoryRoadDeluxe.BattleBayCampaignTrophy")

-- The text key the photo's plate shows for the Campaign.
local CAMPAIGN_NAME = "VictoryRoadDeluxe.BattleBayCampaign"
-- The result's side numbers: the user's side 0 plays home.
local HOME_SIDE = 0

-- The rival of the Campaign's last match while that match is played; nil otherwise.
local last_match_rival = nil

VRFW.on("match:start", function()
  last_match_rival = nil
  local block = Block.read()
  if Block.alive(block) and block.index == Block.RIVALS - 1 then
    last_match_rival = VRFW.ids.unsigned(block.rivals[Block.RIVALS] or 0)
  end
  return nil
end)

-- The rival team of the finished match `result`; 0 when the result names none.
local function rival_of(result)
  local rival = result.user_side == HOME_SIDE and result.away_team or result.home_team
  return VRFW.ids.unsigned(rival or 0) or 0
end

VRFW.on("script:signal:VRFW.match_result", function()
  local expected = last_match_rival
  last_match_rival = nil
  if not expected then
    return nil
  end
  local result = VRFW.match.results.last()
  -- the framework plays the celebration only when the player won the match
  if type(result) ~= "table" then
    return nil
  end
  local rival = rival_of(result)
  if rival ~= expected then
    info(string.format("a match with the Campaign at its last match against %s, not its last rival %s: no celebration",
      VRFW.ids.hex_text(rival), VRFW.ids.hex_text(expected)))
    return nil
  end
  pcall(VRFW.state.set, "VRFW.trophy.name", CAMPAIGN_NAME)
  local sent, why = pcall(VRFW.signal, "VRFW.trophy")
  if not sent then
    warn("the Campaign was won, but the signal VRFW.trophy was not sent: " .. tostring(why))
  end
  return nil
end)
