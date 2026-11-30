-- The era kits: each declared card (the Moment cards) without a moment kit of its own gets the kit his team wore in his era.
-- The rules are the declarations of type VictoryRoadDeluxe.Team.EraKit (Teams/EraKits); the answer is the native table
-- VictoryRoadDeluxe.EraKit (chara_param id -> uniform id) the card look «era_kit» reads (Characters/Outfits/era_kit.toml).
VictoryRoadDeluxe = VictoryRoadDeluxe or {}

local RULE_TYPE = "VictoryRoadDeluxe.Team.EraKit"
local RULE_SCHEMA = 1
local NATIVE_TABLE = "VictoryRoadDeluxe.EraKit"
local PARAM_TABLE, BASE_TABLE, SERIES_TABLE, TEAM_TABLE, UNIFORM_TABLE = "character/chara_param", "character/chara_base",
  "character/chara_series", "character/belong_team", "character/uniform"
local PARAM_LIST, BASE_LIST = "CHARA_PARAM_INFO", "CHARA_BASE_INFO"
local MISSING_CARDS_LOGGED = 20

local unsigned = VRFW.ids.unsigned
local info, warn = VRFW.logger("VictoryRoadDeluxe.EraKits")

local state = { published = false, kits = {} }

--- The rules of every active mod, merged: a later file replaces the lists it writes and adds its eras and team kits.
local function merged_rules()
  local rules = { cards = {}, team_columns = {}, eras = {}, era_order = {}, any_era = true, team_kits = {} }
  for _, file in ipairs(VRFW.files.declarations(RULE_TYPE)) do
    local data = type(file.data) == "table" and file.data or {}
    local declared = type(data.VictoryRoadDeluxe) == "table" and data.VictoryRoadDeluxe.EraKit or nil
    if data.type ~= RULE_TYPE or tonumber(data.schema) ~= RULE_SCHEMA then
      warn(string.format("mods/%s/%s: not %s schema %d: file left out", tostring(file.mod), tostring(file.file), RULE_TYPE, RULE_SCHEMA))
    elseif type(declared) == "table" then
      if type(declared.cards) == "table" then rules.cards = declared.cards end
      if type(declared.team_columns) == "table" then rules.team_columns = declared.team_columns end
      if type(declared.era_order) == "table" then rules.era_order = declared.era_order end
      if type(declared.any_era) == "boolean" then rules.any_era = declared.any_era end
      for series_type, kit_column in pairs(type(declared.eras) == "table" and declared.eras or {}) do
        rules.eras[tonumber(series_type) or -1] = kit_column
      end
      for team, kit_team in pairs(type(declared.team_kits) == "table" and declared.team_kits or {}) do
        local from, to = VRFW.ids.parse(team), VRFW.ids.parse(kit_team)
        if from and to then rules.team_kits[from] = to end
      end
    end
  end
  rules.card_set = {}
  for _, card in ipairs(rules.cards) do
    local param = VRFW.ids.parse(card, { hash_names = true })
    if param then rules.card_set[unsigned(param)] = true end
  end
  return rules
end

--- The file key of a game table and the 1-based raw positions of its named columns.
local function column_positions(table_id, names)
  local position_of = {}
  for position, column in ipairs(VRFW.table.columns(table_id)) do position_of[column] = position end
  local positions = {}
  for _, name in ipairs(names) do
    if not position_of[name] then error(table_id .. ": no column " .. name) end
    positions[name] = position_of[name]
  end
  return VRFW.table.source(table_id), positions
end

--- The game tables the kits are derived from: existing uniforms, series types, team rows and the teams of each
--- character in `needed` (a set keyed by the raw chara_base id, so the walk over every character skips the others cheaply).
local function game_data(rules, needed)
  local data = { uniforms = {}, series_type = {}, teams = {}, characters = {} }
  for _, row in ipairs(VRFW.table.rows(UNIFORM_TABLE)) do data.uniforms[unsigned(row.name_id)] = true end
  for _, row in ipairs(VRFW.table.rows(SERIES_TABLE)) do
    data.series_type[unsigned(row.chara_series_id)] = tonumber(row.chara_series_type) or 0
  end
  for _, row in ipairs(VRFW.table.rows(TEAM_TABLE)) do data.teams[unsigned(row.belong_team_id)] = row end
  local base_columns = { "id", "series" }
  for _, column in ipairs(rules.team_columns) do base_columns[#base_columns + 1] = column end
  local base_key, base_at = column_positions(BASE_TABLE, base_columns)
  local base_positions = {}
  for _, name in ipairs(base_columns) do base_positions[#base_positions + 1] = base_at[name] end
  local id_at = base_at.id
  for _, row in ipairs(VRFW.table.raw(base_key, BASE_LIST, base_positions)) do
    local raw_id = row[id_at]
    if needed[raw_id] then
      local teams = {}
      for _, column in ipairs(rules.team_columns) do teams[#teams + 1] = unsigned(row[base_at[column]]) end
      data.characters[raw_id] = { series = unsigned(row[base_at.series]), teams = teams }
    end
  end
  return data
end

--- The kit a team (or the team whose kits it wears) has in one kit column; 0 when it has none that exists.
local function team_kit(data, rules, team, kit_column)
  for _, candidate in ipairs({ team, rules.team_kits[team] }) do
    local row = data.teams[candidate]
    local kit = row and unsigned(row[kit_column]) or 0
    if kit ~= 0 and data.uniforms[kit] then return kit end
  end
  return 0
end

--- The era kit of a character: his era's kit of his first team that has one, else (any_era) that team's first kit.
local function character_kit(data, rules, character)
  local era_column = rules.eras[data.series_type[character.series] or -1]
  for _, team in ipairs(character.teams) do
    if team ~= 0 then
      if era_column then
        local kit = team_kit(data, rules, team, era_column)
        if kit ~= 0 then return kit, "era" end
      end
      if rules.any_era then
        for _, kit_column in ipairs(rules.era_order) do
          local kit = team_kit(data, rules, team, kit_column)
          if kit ~= 0 then return kit, "other" end
        end
      end
    end
  end
  return 0, nil
end

--- The declared cards without a moment kit of their own ({ param, raw chara id }, first row of each param), the set
--- of their raw chara ids and how many declare their own moment_kit. Every other card costs one lookup.
local function declared_cards(rules)
  local param_key, at = column_positions(PARAM_TABLE, { "id", "chara", "moment_kit" })
  local id_at, chara_at, kit_at = at.id, at.chara, at.moment_kit
  local cards, needed, seen, own = {}, {}, {}, 0
  for _, card in ipairs(VRFW.table.raw(param_key, PARAM_LIST, { id_at, chara_at, kit_at })) do
    local param = unsigned(card[id_at])
    if rules.card_set[param] then
      if param ~= 0 and not seen[param] then
        seen[param] = true
        if unsigned(card[kit_at]) ~= 0 then
          own = own + 1
        else
          cards[#cards + 1] = { param = param, chara = card[chara_at] }
          needed[card[chara_at]] = true
        end
      end
    end
  end
  return cards, needed, own
end

--- chara_param id -> uniform id for every declared card that has no moment kit of its own.
local function derive()
  local rules = merged_rules()
  if next(rules.card_set) == nil or next(rules.eras) == nil then
    info("no cards / eras declared (" .. RULE_TYPE .. "): nothing derived")
    return {}
  end
  local cards, needed, own = declared_cards(rules)
  local data = game_data(rules, needed)
  local kits, count, missing = {}, { era = 0, other = 0, own = own }, {}
  for _, card in ipairs(cards) do
    local character = data.characters[card.chara]
    local kit, how = 0, nil
    if character then kit, how = character_kit(data, rules, character) end
    if kit ~= 0 then
      kits[card.param] = kit
      count[how] = count[how] + 1
    else
      missing[#missing + 1] = VRFW.ids.hex_text(card.param)
    end
  end
  info(string.format("%d card(s) with an era kit (%d of their era, %d of another era of their team); %d declare their own moment_kit; %d not derivable%s",
    count.era + count.other, count.era, count.other, count.own, #missing,
    #missing > 0 and (": " .. table.concat(missing, ", ", 1, math.min(#missing, MISSING_CARDS_LOGGED))) or ""))
  return kits
end

-- The kits are derived at script load (file tables only, off the game thread) and kept between starts; the game-thread
-- publish only writes the native table, as a job (VRFW.job) so a slot load never waits for it.
local derived_ok, derived_kits = pcall(VRFW.derived, "era_kits", nil, derive)
local PUBLISH_JOB = "publish era kits"

--- The job body: the native table's entries from the derived kits; published only once the table is written.
local function publish()
  local kits = derived_kits
  if not derived_ok then
    warn("not derived (" .. tostring(kits) .. "): the cards keep only their declared moment_kit")
    kits = {}
  end
  local entries = {}
  for param, kit in pairs(kits) do
    entries[#entries + 1] = { param, kit }
    VRFW.job.step()
  end
  local written, problem = pcall(VRFW.native.table_replace, NATIVE_TABLE, nil, entries)
  if not written then warn("native table " .. NATIVE_TABLE .. " not written: " .. tostring(problem)) end
  state.kits, state.published = kits, true
  derived_kits = nil
end

local function start_publish()
  if not state.published and not VRFW.job.running(PUBLISH_JOB) then VRFW.job.start(PUBLISH_JOB, publish) end
end

--- The era kit (uniform id) of a card (chara_param id); 0 when it has none.
function VictoryRoadDeluxe.EraKitOf(card)
  if not state.published then
    start_publish()
    VRFW.job.finish(PUBLISH_JOB)
  end
  return state.kits[unsigned(card)] or 0
end

VRFW.on("save:slot_load", start_publish)
VRFW.on("menu:open:post", start_publish)
