--- Advanced: Library: real player data of a character or card.
local M = {}

local u32 = VRFW.ids.unsigned
local _, warn = VRFW.logger("real_players")

local PREBUILT = nil   -- the prebuilt table `real_players` (built in Rust): [character] = true or the reason

local function prebuilt()
  if PREBUILT ~= nil then return PREBUILT end
  local ok, t = pcall(VRFW.prebuilt, "real_players")
  if ok and type(t) == "table" then
    PREBUILT = t
  else
    PREBUILT = {}
    warn("prebuilt table real_players not readable (" .. tostring(t) .. "): no character can be told")
  end
  return PREBUILT
end

--- Advanced: a character (chara_base id) -> true / false (+ reason: "no_face", "no_player_body", "no_profile") / nil
--- (cannot tell)
function M.of_character(base)
  local a = prebuilt()[u32(base)]
  if a == nil then return nil end
  if a == true then return true end
  return false, a
end

--- Advanced: a card (chara_param id) -> as of_character of its character
M.of_card = VRFW.ids.per_card(M.of_character)

return M
