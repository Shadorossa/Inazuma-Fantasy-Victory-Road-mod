--- Advanced: Library: what the rival players rule (Features/Docks/Scripts/rival_players.lua) set up for the current match, for the mods
--- that train those rivals. Each script runs in its own Lua state, so the rule answers through flags and a signal, and
--- these functions read and write them from any script.

local M = {}

local u32 = VRFW.ids.unsigned

--- Advanced: The prefix of the flags the rule and the training mods share.
M.FLAG = "VRFW.rival_players"
--- Advanced: The signal a training mod sends when its recorded training is complete.
M.TRAINED_SIGNAL = M.FLAG .. ".trained"

--- Advanced: The rivals of the current match: { game, difficulty, play_mode, level, cards = { { card, place, training }, ... } }, or nil when the rule set up none.
--- `training`: the stat indices his team member row asks his training to spend points on, first to last (member key
--- `training`), nil = his position's.
function M.applied()
  local count = math.floor(tonumber(VRFW.flag(M.FLAG .. ".count")) or 0)
  if count <= 0 then
    return nil
  end
  local number = function(name)
    return tonumber(VRFW.flag(M.FLAG .. "." .. name))
  end
  local mode = number("play_mode")
  local rivals = { game = number("game"), difficulty = number("difficulty"), play_mode = mode ~= -1 and mode or nil, level = number("level"), cards = {} }
  for k = 1, count do
    local wish = {}
    for n = 1, math.floor(number("wish." .. k .. ".count") or 0) do
      local i = number("wish." .. k .. "." .. n)
      if i then wish[#wish + 1] = math.floor(i) end
    end
    rivals.cards[k] = { card = u32(number("card." .. k) or 0), place = math.floor(number("place." .. k) or 0), training = #wish > 0 and wish or nil }
  end
  return rivals
end

--- Advanced: Records a mod's training of rival `card`: its archetype index (or nil), floors and points (stat index -> value).
function M.set_training(card, archetype, floors, points)
  if archetype ~= nil then
    pcall(VRFW.set_flag, string.format("%s.archetype.%d", M.FLAG, card), archetype)
  end
  for i, value in pairs(floors or {}) do
    pcall(VRFW.set_flag, string.format("%s.floor.%d.%d", M.FLAG, card, i), value)
  end
  for i, value in pairs(points or {}) do
    pcall(VRFW.set_flag, string.format("%s.trained.%d.%d", M.FLAG, card, i), value)
  end
end

--- Advanced: Tells the rule that the recorded training is complete, so it applies it to the rivals.
function M.trained()
  pcall(VRFW.signal, M.TRAINED_SIGNAL)
end

return M
