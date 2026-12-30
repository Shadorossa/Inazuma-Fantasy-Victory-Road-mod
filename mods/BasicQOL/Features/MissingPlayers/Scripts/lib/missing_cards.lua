-- The copies the save has of each card, and the players it has no copy of: what the bank lists faded
-- (Features/MissingPlayers) and what the team planner plans and places (Features/TeamPlanner).
local M = {}

local info, warn = VRFW.logger("missing_players")
local u32 = VRFW.ids.unsigned

-- options.toml [config.team_planner]: the rarity rule and how long the owned copies are kept, read strictly.
-- Another mod sets values of the rule over the config with a BasicQOL.TeamPlanner declaration (a file or an embed).
local RULE_KIND = "BasicQOL.TeamPlanner"
local RULE, NOTES = VRFW.rarity_rule.from(VRFW.rarity_rule.with_declared(VRFW.settings.of_type("team_planner", "table"), RULE_KIND),
  "options.toml [config.team_planner] and the " .. RULE_KIND .. " files")
for _, note in ipairs(NOTES) do warn(note) end
local OWNED_TTL_MS = VRFW.settings.get("team_planner.owned_ttl_ms", 0, 60000)

--- The rarity rule of [config.team_planner] (VRFW.rarity_rule).
M.RULE = RULE
info("rule: " .. VRFW.rarity_rule.text(RULE))

local owned_cache, owned_at = nil, nil

--- param -> { { h, rarity, level } ... } of the saved characters the bank can list now, kept OWNED_TTL_MS.
function M.owned()
  local now = VRFW.now_ms()
  if owned_cache and owned_at and now - owned_at < OWNED_TTL_MS then return owned_cache end
  local index = {}
  -- one columns read (the saved rarity is a column): a VRFW.character.record call per saved character was ~25 ms of
  -- the plan bank's open (owner log 2026-12-11)
  local ok, columns = pcall(VRFW.character.saved_columns, { "handle", "param", "level", "rarity" }, { listed = 1 })
  if ok and type(columns) == "table" then
    for n, handle in ipairs(columns.handle) do
      local h, p = math.floor(handle), u32(columns.param[n])
      if h ~= 0 and p ~= 0 then
        index[p] = index[p] or {}
        table.insert(index[p], { h = h, rarity = math.floor(columns.rarity[n] or 0), level = math.floor(columns.level[n] or 0) })
      end
    end
  else
    warn("saved characters not read (" .. tostring(columns) .. ")")
  end
  owned_cache, owned_at = index, now
  return index
end

--- The copies are read again at the next M.owned.
function M.forget()
  owned_cache = nil
end

-- The normal card of every character that has a series, in the catalogue's order: { { base, param } }. A character a mod
-- hides has none (VRFW.rarity_rule.normal_cards), and one without a face icon is left out: the game draws Mark's face for
-- him (the story versions of a character, c01000100_5000).
local NO_FACE = "no_face"   -- the reason of VRFW.real_players
local every_player = nil
local function players()
  every_player = every_player or VRFW.derived("basicqol_missing_players", VRFW.rarity_rule.text(RULE), function()
    local cards, n = VRFW.rarity_rule.normal_cards(RULE)
    local Catalogue = VRFW.catalogue
    local out, faceless = {}, 0
    for base, param in pairs(cards) do
      local rank = Catalogue.character_rank(base)
      if rank < Catalogue.NO_RANK then
        local _, reason = VRFW.real_players.of_character(base)
        if reason == NO_FACE then faceless = faceless + 1 else out[#out + 1] = { base, param, rank } end
      end
    end
    table.sort(out, function(a, b)
      if a[3] ~= b[3] then return a[3] < b[3] end
      return a[1] < b[1]
    end)
    info(string.format("%d character(s) of a series (of %d with a normal card), %d without a face icon left out", #out, n, faceless))
    return out
  end)
  return every_player
end

-- The names of the players in language `lang` as the game shows them: { name = { [param] }, reading = { [param] } (only
-- where it differs: Japanese), sorted = { param, … } by name }.
local function build_names(lang)
  local Names = VRFW.names
  local list, ids, id_of = players(), {}, {}
  for _, player in ipairs(list) do
    local ok, chara = pcall(VRFW.character.character, player[1])
    local id = ok and type(chara) == "table" and u32(chara.name_text or 0) or 0
    if id ~= 0 then
      ids[#ids + 1] = id
      id_of[player[2]] = id
    end
  end
  local shown = Names.shown_chara_names(ids, lang)
  local raw = Names.texts("chara_text", lang, ids, Names.shown_key(lang, "chara_text"))
  local out, keys, param_of = { name = {}, reading = {}, sorted = {} }, {}, {}
  for at, player in ipairs(list) do
    local param = player[2]
    local id = id_of[param]
    local name = id ~= nil and shown[id] or ""
    if name ~= "" then
      out.name[param] = name
      local reading = raw[id] ~= nil and Names.furigana_reading(raw[id]) or name
      if reading ~= name and raw[id]:find("[", 1, true) then out.reading[param] = reading end
      local key = VRFW.text_fold.fold(out.reading[param] or name) .. "\0" .. string.format("%06d", at)
      keys[#keys + 1], param_of[key] = key, param
    end
  end
  table.sort(keys)
  for i, key in ipairs(keys) do out.sorted[i] = param_of[key] end
  return out
end

local kept_names, kept_of = nil, nil

--- build_names of the game's language, kept between starts.
function M.names()
  local lang = VRFW.files.game_language()
  local file = VRFW.names.shown_key(lang, "chara_text") or ""
  if kept_names == nil or kept_of ~= lang .. file then
    kept_names = VRFW.derived("basicqol_missing_player_names_" .. lang, { VRFW.rarity_rule.text(RULE), file },
      function() return build_names(lang) end)
    kept_of = lang .. file
  end
  return kept_names
end

-- Built (or read from the derived cache) at script load, off the game thread: the list built on the plan bank's first
-- open held one game frame 159 ms (owner log 2026-12-11).
players()
do
  local ok, why = pcall(M.names)
  if not ok then info("names not ready at load, read at their first use: " .. tostring(why)) end
end

--- The normal card of every player the save has no copy of (any card of him), in the catalogue's order.
--- A card's character comes from the framework's character index (VRFW.character.base_of): a whole chara_param
--- table.rows read here was 96 ms of the plan bank's open (owner log 2026-12-11).
function M.missing()
  local have = {}
  for param in pairs(M.owned()) do
    local base = VRFW.character.base_of(param)
    if base then have[u32(base)] = true end
  end
  local out = {}
  for _, player in ipairs(players()) do
    if not have[player[1]] then out[#out + 1] = player[2] end
  end
  return out
end

return M
