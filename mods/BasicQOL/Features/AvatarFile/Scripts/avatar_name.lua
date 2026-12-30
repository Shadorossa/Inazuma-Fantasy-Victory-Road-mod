-- Avatar names: how long a name and a nickname the avatar editor's keyboard takes (options.toml [config.avatar_name]),
-- answered to the patch Patches/chara_edit_parts_menu_name/400_name_length.lua.
BasicQOL = BasicQOL or {}
BasicQOL.AvatarName = BasicQOL.AvatarName or {}

local _, warn = VRFW.logger("avatar name")

local NAME_LENGTH = VRFW.config("avatar_name.name_length", 20, 12, 47)
local NICKNAME_LENGTH = VRFW.config("avatar_name.nickname_length", 12, 5, 47)

--- CMND_BASICQOL_AVATAR_NAME_SETTINGS: ok, the longest name and nickname (characters), the bytes of UTF-8 the save keeps
--- of each (its field holds an ending zero too). False when the game profile does not say how much the save keeps.
function BasicQOL.AvatarName.Settings()
  local found, missing = VRFW.game.fields({ bytes = "CharaEdit.NameBytes" })
  if not found then
    warn("the game profile has no " .. tostring(missing) .. ": the game's name lengths stay")
    return false
  end
  return true, NAME_LENGTH, NICKNAME_LENGTH, found.bytes - 1
end
