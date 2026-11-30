-- A command effect row whose icon cell is no game icon number but the hash of a sprite name draws that sprite
-- (the sprites of Images/SpiritPassiveIcons in the team buff atlas). Definitions only: one wrap of the game's function.
VictoryRoadDeluxe = VictoryRoadDeluxe or {}
VictoryRoadDeluxe.SpiritPassiveIcons = VictoryRoadDeluxe.SpiritPassiveIcons or {}

do
  local S = VictoryRoadDeluxe.SpiritPassiveIcons
  local LARGEST_GAME_ICON_NUMBER = 65535  -- the game's icon numbers are small; a sprite name hash is a 32-bit value
  local U32_RANGE = 4294967296            -- a hash read as a signed number comes back as unsigned

  local function is_sprite_hash(icon_type)
    return type(icon_type) == "number" and (icon_type < 0 or icon_type > LARGEST_GAME_ICON_NUMBER)
  end

  if type(GeTeamBuffIconTextureName) == "function" and GeTeamBuffIconTextureName ~= S.icon_name then
    local game_icon_name = GeTeamBuffIconTextureName
    S.icon_name = function(icon_type, ...)
      local sprite = game_icon_name(icon_type, ...)
      if (sprite == nil or sprite == 0) and is_sprite_hash(icon_type) then
        if icon_type < 0 then return icon_type + U32_RANGE end
        return icon_type
      end
      return sprite
    end
    GeTeamBuffIconTextureName = S.icon_name
  end
end
