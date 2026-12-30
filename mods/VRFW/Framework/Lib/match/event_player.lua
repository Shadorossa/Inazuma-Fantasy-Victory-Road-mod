-- Which players an event must be of: those of an element, of a position or of a team (docs/framework/daily-board.md «The player of the day»).
--- Library: the players a declaration asks an event to be of (`player` + `among`), as sets of cards of the character index.

local M = {}

-- What each word of `player` reads in `among`: the value the character index asks for, and the text that names it.
local KINDS = {
  element = function(word)
    return VRFW.enum_value("chara_element", word), "VRFW.element_" .. word
  end,
  position = function(word)
    return VRFW.enum_value("chara_position", word), "VRFW.position_" .. word:lower()
  end,
  team = function(word)
    local id = VRFW.ids.parse(word, { hash_names = true })
    local team = id and VRFW.catalogue.team(id)
    return team and id, team and team.name_text
  end,
}

--- Internal: The players declaration `v` lets count (its `player` and `among`): { kind, choices = { { word, value, name } } },
--- `name` the text that says it; nil without `player`; nil and the reason when it cannot be read. Call: at load or in a handler.
function M.parse(v)
  if v.player == nil then return nil, v.among ~= nil and "among needs player" or nil end
  local read = KINDS[v.player]
  if read == nil then return nil, "player must be element, position or team" end
  local choices = {}
  for _, word in ipairs(v.among or {}) do
    local value, name = read(word)
    if value == nil then return nil, string.format("%s is not a %s of the game or of an active mod", tostring(word), v.player) end
    choices[#choices + 1] = { word = word, value = value, name = name }
  end
  if #choices == 0 then return nil, "player needs among: the values it can be" end
  return { kind = v.player, choices = choices }
end

--- Internal: The choice of `players` written `word`; nil when it has none.
function M.choice(players, word)
  for _, choice in ipairs(players.choices) do
    if choice.word == word then return choice end
  end
  return nil
end

--- Internal: The cards of `choice` of `players`, as a set of card ids, read once. Call: in a handler.
function M.cards(players, choice)
  if choice.cards == nil then
    choice.cards = {}
    for _, card in ipairs(VRFW.character.select({ [players.kind] = choice.value })) do
      choice.cards[VRFW.ids.unsigned(card)] = true
    end
  end
  return choice.cards
end

--- Internal: True when the actor of event `ev` is one of the players of `choice`. Call: in a handler.
function M.holds(players, choice, ev)
  local card = type(ev) == "table" and type(ev.actor) == "table" and ev.actor.card or nil
  return card ~= nil and M.cards(players, choice)[VRFW.ids.unsigned(card)] == true
end

return M
