--- Advanced: Library: the technique looks (`VRFW.TechniqueLook`, schema 1; docs/framework/technique-look.md): the card look
--- and the level rule of the special moves of one move kind, read once from every active mod's TechniqueLooks/*.toml.

local M = {}

--- Advanced: The declaration type of the technique looks.
M.TYPE = "VRFW.TechniqueLook"

local _, warn = VRFW.logger("technique_looks")
local u32 = VRFW.ids.unsigned

local BY_KIND = nil   -- [kind word] = { key, card_plate, row_plate, icon, power, tension, levelable }
local BY_MOVE = {}    -- [move] = its look, or false for a move without one

local function sprite(name)
  return type(name) == "string" and name ~= "" and name or nil
end

-- every declared look by kind word, read once; a later declaration of a kind replaces the earlier (load order)
local function looks()
  if BY_KIND then return BY_KIND end
  BY_KIND = {}
  local schema, why = VRFW.declarations.schema(M.TYPE)
  if not schema then
    warn(tostring(why))
    return BY_KIND
  end
  for _, d in ipairs(VRFW.declarations.load(schema, warn)) do
    local v = d.v
    if d.entry == "TechniqueLook" and type(v.kind) == "string" and v.kind ~= "" then
      if next(VRFW.move_kinds.moves_of_kind(v.kind)) == nil then
        warn(string.format("%s: kind %q has no move (a word of [move_kinds], passive block schema): left out", d.key, v.kind))
      else
        BY_KIND[v.kind] = { key = d.key, card_plate = sprite(v.card_plate), row_plate = sprite(v.row_plate),
          icon = sprite(v.icon), power = v.power ~= false, tension = v.tension ~= false, levelable = v.levelable ~= false }
      end
    end
  end
  return BY_KIND
end

--- Advanced: The look of move `skill`: the look of its most precise kind that has one ({ key, card_plate, row_plate,
--- icon, power, tension, levelable }; nil sprites = the game's), nil when none of its kinds has one.
function M.of(skill)
  local id = u32(tonumber(skill) or 0)
  if id == 0 then return nil end
  local known = BY_MOVE[id]
  if known ~= nil then return known or nil end
  local all, look = looks(), false
  for _, kind in ipairs(VRFW.move_kinds.of(id)) do
    if all[kind] then
      look = all[kind]
      break
    end
  end
  BY_MOVE[id] = look
  return look or nil
end

--- Advanced: False when move `skill` is of a kind whose look says it never gains a grade.
function M.levelable(skill)
  local look = M.of(skill)
  return look == nil or look.levelable
end

--- Advanced: The kind words that have a look, sorted (the log line of the command script).
function M.kinds()
  local out = {}
  for kind, look in pairs(looks()) do out[#out + 1] = kind .. " (" .. look.key .. ")" end
  table.sort(out)
  return out
end

return M
