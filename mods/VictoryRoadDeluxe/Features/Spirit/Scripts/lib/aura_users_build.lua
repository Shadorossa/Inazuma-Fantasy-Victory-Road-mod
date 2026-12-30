-- Spirit library: the build of who can use a miximax or a mode change (derived table `aura_users`, module form; read by
-- aura_users.lua).
local u32 = VRFW.ids.unsigned

local AURAS, CHARACTERS, FORM_PAIRS = "skill/aura_skill", "character/chara_base", "character/chara_mode_change"
local GROUPS, GROUP_ROWS = "skill/change_aura_skill_info", "skill/change_aura_skill_data"

local function whole(v) return math.floor(tonumber(v) or 0) end

-- The character (chara_base id) of card `card`, 0 when the card is unknown.
local function character_of(card)
  card = u32(card or 0)
  local known = card ~= 0 and VRFW.character.card(card) or nil
  return known and u32(known.base) or 0
end

-- { [aura command] = { type, partner = its character, form = the fused owner's card, owners = { character } } }
local function read_auras()
  local out, order = {}, {}
  for i, r in ipairs(VRFW.table.rows(AURAS, { "id", "c10", "aura_chara", "chara_param" })) do
    local aura = { type = whole(r.c10), partner = u32(r.aura_chara or 0), form = u32(r.chara_param or 0), owners = {} }
    out[u32(r.id)], order[i] = aura, aura
  end
  local file = VRFW.table_files.file_name(VRFW.table_files.AURA_SKILL_CONFIG)
  local refs = VRFW.table.raw(file, "AURA_CMD_INFO_REF_CHARA", { 1, 2 })
  local owners = VRFW.table.raw(file, "AURA_CMD_CHARA", { 1 })
  if #refs ~= #order then error("the owner lists do not match the aura rows") end
  for i, aura in ipairs(order) do
    local first = whole(refs[i][1])
    for k = first + 1, first + whole(refs[i][2]) do
      local owner = owners[k] and u32(owners[k][1] or 0) or 0
      if owner ~= 0 then aura.owners[#aura.owners + 1] = owner end
    end
  end
  return out
end

-- { [any command of a shared aura] = its rows { command, card } }
local function read_groups()
  local rows, out = VRFW.table.rows(GROUP_ROWS, { "id", "chara_param_id" }), {}
  local groups = {}
  for _, g in ipairs(VRFW.table.rows(GROUPS, { "id", "data" })) do
    local list = {}
    if type(g.data) == "table" then
      for k = whole(g.data.start) + 1, whole(g.data.start) + whole(g.data.count) do
        local r = rows[k]
        if r then list[#list + 1] = { command = u32(r.id or 0), card = u32(r.chara_param_id or 0) } end
      end
    end
    groups[#groups + 1] = { id = u32(g.id), list = list }
    out[u32(g.id)] = list
  end
  -- a user's own command stands for the whole aura too, unless it heads a group of its own
  for _, g in ipairs(groups) do
    for _, r in ipairs(g.list) do out[r.command] = out[r.command] or g.list end
  end
  return out
end

-- { [character] = the character of his mode form }: the first pair of each character counts (his cards of every rarity
-- turn into the same one); and { [character] = { his cards that have a form } }, in the table's order
local function read_forms()
  local out, cards = {}, {}
  for _, r in ipairs(VRFW.table.rows(FORM_PAIRS)) do
    local from, to = character_of(r[1]), character_of(r[2])
    if from ~= 0 and to ~= 0 then
      out[from] = out[from] or to
      cards[from] = cards[from] or {}
      table.insert(cards[from], u32(r[1]))
    end
  end
  return out, cards
end

-- { [character] = true } of every character with a model
local function read_models()
  local out = {}
  for _, r in ipairs(VRFW.table.rows(CHARACTERS, { "id", "model" })) do
    if u32(r.model or 0) ~= 0 then out[u32(r.id)] = true end
  end
  return out
end

return function()
  local forms, cards = read_forms()
  return { auras = read_auras(), groups = read_groups(), forms = forms, form_cards = cards, models = read_models() }
end
