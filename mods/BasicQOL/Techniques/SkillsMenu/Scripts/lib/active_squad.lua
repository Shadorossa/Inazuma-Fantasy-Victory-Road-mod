-- The members of the active squad in squad order, with each one's card, base character, main position and level.
--- Library: the active squad of BasicQOL's scripts (game global basicqol_party, Techniques/TechPreview/tech_preview.toml).

local M = {}

local u32 = VRFW.ids.unsigned
local Squads = VRFW.squads

--- The members of the active squad: a list of { hdl, param, base, position, slot, level }, or nil and why.
function M.members()
  local party = VRFW.game.global("basicqol_party")
  if party == nil then return nil, "no party" end
  local logical = Squads.active(party)
  if logical == nil or logical >= Squads.layout().set_count then return nil, "no active squad" end
  local team = Squads.squad(logical, party)
  if team == nil then return nil, "no squad data" end
  local out = {}
  for _, member in ipairs(Squads.members(team, 0)) do
    local okr, r = pcall(VRFW.character.record, member.handle)
    if okr and type(r) == "table" and type(r.param) == "number" then
      local okc, card = pcall(VRFW.character.card, r.param)
      card = okc and card or nil
      out[#out + 1] = { hdl = member.handle, param = u32(r.param), base = card and card.base or nil,
        position = card and tonumber(card.position) or 0, slot = member.slot, level = tonumber(r.level) or 0 }
    end
  end
  if #out == 0 then return nil, "the active squad is empty" end
  return out
end

--- The moves card `param` learns: [move] = the level it learns it at; an empty table when the card has none.
function M.learn_set(param)
  local out = {}
  local ok, set = pcall(VRFW.learn.learnset, param)
  if not ok or type(set) ~= "table" then return out end
  for _, entry in ipairs(set) do
    if type(entry) == "table" then
      local move = u32(entry[1] or entry.move or 0)
      if move ~= 0 then out[move] = tonumber(entry[2] or entry.level) or 0 end
    end
  end
  return out
end

--- The level card `param` learns move `skill` at, or nil when it never learns it.
function M.learn_level(param, skill)
  return M.learn_set(param)[u32(skill)]
end

return M
