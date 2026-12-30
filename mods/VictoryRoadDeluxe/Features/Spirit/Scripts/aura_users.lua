-- vrfw: library = true
-- Who can use a miximax, a mode change or an awakening that needs an ideal miximax, and the character each of them turns
-- into: the «Habilidades» screen shows
-- them (Features/Keshin/Graft/victoryroaddeluxe_keshin_skill_model, skill_users.lua).
-- * A miximax command names its owner and the card of the owner already fused (`chara_param`). Players who share one
--   miximax each have a command of their own: `skill/change_aura_skill_info` lists them as (command, card) under the
--   miximax's first command.
-- * The game's mode changes name only their owner; `character/chara_mode_change` pairs his card with the one of his form.
-- * An awakening of ideal_miximax.lua is for every player with a miximax of his own (Ideal.People, the rule its slot
--   follows); he shows in his first one.
VictoryRoadDeluxe = VictoryRoadDeluxe or {}
local AuraUsers = {}
VictoryRoadDeluxe.AuraUsers = AuraUsers

local u32 = VRFW.ids.unsigned
local _, warn = VRFW.logger("aura users")

local function character_of(card)
  card = u32(card or 0)
  return card ~= 0 and VictoryRoadDeluxe.Pairing.CharacterOf(card) or 0
end

-- The four tables of lib/aura_users_build.lua, read at load (owner log 2026-12-28: 211 ms at the first miximax shown);
-- false when they cannot be read.
local ok, data = pcall(VRFW.derived, "aura_users", nil, "lib/aura_users_build")
if not ok then
  warn("not readable: " .. tostring(data))
  data = false
end

--- (aura command) -> own, users: `own` = the aura's own character has a model to show (a mode change has none: it shows
--- its user's form); `users` = "user:form,…", one entry per character who can use it, in the game's order: his
--- character id and the one he turns into (0 = not known). For an awakening that needs an ideal miximax an entry goes on
--- ":partner:count": who his first miximax is with and how many he has; with `chara` (a character) a third answer, the
--- entry that is any version of him (0 = none).
function AuraUsers.Of(move, chara)
  local id = u32(move or 0)
  local Ideal = VictoryRoadDeluxe.IdealMiximax
  if Ideal.Needs(id) then
    local list, at = {}, 0
    for i, p in ipairs(Ideal.People()) do
      if u32(chara or 0) ~= 0 and Ideal.SamePerson(p.chara, chara) then at = i end
      list[i] = string.format("%.0f:%.0f:%.0f:%d", p.chara, u32(p.looks[1].look), u32(p.looks[1].partner), #p.looks)
    end
    return false, table.concat(list, ","), at
  end
  local d = data
  local aura = d and d.auras[id] or nil
  if not aura then return false, "" end
  local mode_change = aura.type == VRFW.aura_type("mode_change")
  local list, seen = {}, {}
  local function add(user, form)
    if user ~= 0 and not seen[user] then
      seen[user] = true
      list[#list + 1] = string.format("%.0f:%.0f", user, form)
    end
  end
  if mode_change then
    for _, owner in ipairs(aura.owners) do add(owner, d.forms[owner] or 0) end
    if #list == 0 then add(aura.partner, d.forms[aura.partner] or 0) end
  else
    for _, r in ipairs(d.groups[id] or {}) do
      local own = d.auras[r.command]
      add(character_of(r.card), own and character_of(own.form) or 0)
    end
    if #list == 0 then
      for _, owner in ipairs(aura.owners) do add(owner, character_of(aura.form)) end
    end
  end
  return not mode_change and d.models[aura.partner] == true, table.concat(list, ",")
end

-- The skill board's reads of a player's six moves (its own VM: VRFW.call_script, as miximax.lua reads them)
local BOARD_OPEN, BOARD_CARD = "VictoryRoadDeluxe.SkillBoard.MovesAndOpen", "VictoryRoadDeluxe.SkillBoard.CardMoves"

local function board(fn, arg)
  local ok, answer = pcall(VRFW.call_script, fn, arg)
  if ok and type(answer) == "table" then return answer end
  warn(string.format("%s(%08X): %s", fn, arg, tostring(answer)))
  return {}
end

-- The moves of saved player `hdl` a match gives him: those on a slot his level has opened.
local function moves_of_player(hdl)
  local answer, out = board(BOARD_OPEN, hdl), {}
  for slot, move in ipairs(answer.moves or {}) do
    if answer.open[slot] then out[#out + 1] = u32(move or 0) end
  end
  return out
end

-- The saved player whose card is one of `cards`: the one of the highest level, the oldest of them; 0 when none is saved.
local function saved_player(cards)
  local ok, saved = pcall(VRFW.character.saved_columns, { "handle", "param", "level", "listed", "get_order" })
  if not ok or type(saved) ~= "table" then return 0 end
  local wanted = {}
  for _, card in ipairs(cards) do wanted[card] = true end
  local best = nil
  for i, param in ipairs(saved.param or {}) do
    if wanted[u32(param)] and saved.listed[i] == 1 and (best == nil or saved.level[i] > saved.level[best]
        or saved.level[i] == saved.level[best] and saved.get_order[i] < saved.get_order[best]) then
      best = i
    end
  end
  return best and u32(saved.handle[best]) or 0
end

--- (mode change, user character, player) -> n, move1..moveN: the moves `user` plays with that mode change in a match.
--- The game gives the form no moves of its own: its unit takes the six moves of the player's own record
--- (docs/framework/transform-layers.md), so they are those of the player the picker picks for (`player`, a card handle,
--- 0 on the «Habilidades» screen) when he is that character, else of the club's player of that character, else the set
--- moves of his card. The change carrier gives the moves of the change partner of `player`. 0 when nothing is known.
function AuraUsers.ModeChangeMoves(move, user, player)
  user, player = u32(user or 0), u32(player or 0)
  local partner = VictoryRoadDeluxe.ChangeMode.CarrierPartner(move, player)
  local moves
  if partner ~= nil then
    moves = partner ~= 0 and moves_of_player(partner) or {}
  else
    local d = data
    local cards = d and d.form_cards[user] or {}
    local picked = player ~= 0 and VictoryRoadDeluxe.Pairing.Card(player) or nil
    local hdl = picked and picked.chara == user and player or saved_player(cards)
    if hdl ~= 0 then
      moves = moves_of_player(hdl)
    else
      moves = cards[1] and board(BOARD_CARD, cards[1]) or {}
    end
  end
  local out = {}
  for _, m in ipairs(moves) do
    if u32(m or 0) ~= 0 then out[#out + 1] = u32(m) end
  end
  return #out, table.unpack(out)
end

return AuraUsers
