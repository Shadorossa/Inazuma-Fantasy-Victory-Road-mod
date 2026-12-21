--- Advanced: Library: what the rival players rule (Features/Docks/Scripts/rival_players.lua) set up for the current match, for the mods
--- that train those rivals. Each script runs in its own Lua state, so the rule answers through flags and a signal, and
--- these functions read and write them from any script.

local M = {}

local u32 = VRFW.ids.unsigned

--- Advanced: The prefix of the flags the rule and the training mods share.
M.FLAG = "VRFW.rival_players"
--- Advanced: The signal a training mod sends when its recorded training is complete.
M.TRAINED_SIGNAL = M.FLAG .. ".trained"

-- the stats a split holds, by stat index (VRFW.training.STATS)
local SPLIT_STATS = VRFW.training.COUNT

--- Advanced: Writes the split by hand of the rival in place `k` of the rule's list (nil: none): { position = position
--- code or nil, level = the level the points were trained at or nil (the stat curve's reference level), [stat index] = points }.
function M.put_split(k, split)
  local key = string.format("%s.split.%d", M.FLAG, k)
  pcall(VRFW.set_flag, key, split and 1 or 0)
  if not split then return end
  pcall(VRFW.set_flag, key .. ".position", split.position or 0)
  pcall(VRFW.set_flag, key .. ".level", split.level or 0)
  for i = 0, SPLIT_STATS - 1 do
    pcall(VRFW.set_flag, key .. "." .. i, split[i] or 0)
  end
end

--- Advanced: The rivals of the current match: { game, team, difficulty, play_mode, level, cpu, cards = { { card, place, split }, ... } },
--- or nil when the rule set up none. `cpu`: the match trains its rivals (the CPU spreads the free points of every
--- rival without a split). `split`: his training split by hand (team member key `training`, docs/framework/training.md):
--- { position = position code or nil, level = the level the points were trained at or nil (the stat curve's reference
--- level), [stat index] = points }, nil = none.
function M.applied()
  local count = math.floor(tonumber(VRFW.flag(M.FLAG .. ".count")) or 0)
  if count <= 0 then
    return nil
  end
  local number = function(name)
    return tonumber(VRFW.flag(M.FLAG .. "." .. name))
  end
  local mode = number("play_mode")
  local rivals = { game = number("game"), team = u32(number("team") or 0), difficulty = number("difficulty"), play_mode = mode ~= -1 and mode or nil, level = number("level"),
    cpu = number("cpu") == 1, cards = {} }
  for k = 1, count do
    local split = nil
    if number("split." .. k) == 1 then
      local position = math.floor(number("split." .. k .. ".position") or 0)
      local level = math.floor(number("split." .. k .. ".level") or 0)
      split = { position = position ~= 0 and position or nil, level = level > 0 and level or nil }
      for i = 0, SPLIT_STATS - 1 do split[i] = math.floor(number("split." .. k .. "." .. i) or 0) end
    end
    rivals.cards[k] = { card = u32(number("card." .. k) or 0), place = math.floor(number("place." .. k) or 0), split = split }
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
