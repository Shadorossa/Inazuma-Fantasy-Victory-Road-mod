-- BasicQOL shout badges: a microphone on a special move the row's player shouts in the voice the game speaks
-- (CMND_VRFW_SOUND_SHOUT), registered as a VRFW move badge (a provider with a badge in VRFW.move_badge_providers,
-- drawn in the badge strip of the graft vrfw_move_badges). The badge is also BasicQOL.shout_badge: the skill board's
-- combo partner row (basicqol_cp_skill_board.lua) puts the same microphone on each partner face that shouts the move.

local ID = "BasicQOL.shout"
local SHOUT = @crc:CMND_VRFW_SOUND_SHOUT@

VRFW = VRFW or {}
VRFW.move_badge_providers = VRFW.move_badge_providers or {}

-- Registered once per VM.
local registered = {}
for _, provider in ipairs(VRFW.move_badge_providers) do
  if type(provider) == "table" and provider.id ~= nil then
    registered[provider.id] = true
  end
end

if not registered[ID] then
  BasicQOL = BasicQOL or {}
  BasicQOL.shout_badge = {
    -- Its place in the badge row: options.toml [config.move_badges] shout.
    order_key = {"BasicQOL", "move_badges.shout"},
    -- A sprite of icon_common (VRFW.move_badges.ICON_TEX), redirected to the mod's own atlas.
    sprite = @crc:basicqol_icon_voice@,
    has = function(skill, chara)
      if type(chara) ~= "number" or chara == 0 then
        return false
      end
      return VRFW.host.command(SHOUT, chara, skill) == true
    end,
  }
  table.insert(VRFW.move_badge_providers, {id = ID, badge = BasicQOL.shout_badge})
end

