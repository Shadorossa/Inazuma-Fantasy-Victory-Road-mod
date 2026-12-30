-- Names as the game shows them: characters, teams and cards, by language. Call: at load or in a handler.
--- Library: game text lookups for character, team and card names by language.

local GT = {}

local TEXT_DIR = "data/common/text/"
local FALLBACK = "en"

local cache = {}

--- Advanced: The game key of text table `tbl` in language `lang` (data/common/text/<lang>/<tbl><tag>.cfg.bin); `tag` names a served copy.
function GT.text_key(lang, tbl, tag)
  return TEXT_DIR .. lang .. "/" .. tbl .. (tag or "") .. ".cfg.bin"
end

--- Advanced: The path the engine opens for text table `tbl` in language `lang` (lowercase, `/`), as a redirect filter matches it.
function GT.text_path(lang, tbl)
  return "/text/" .. string.lower(lang) .. "/" .. tbl .. ".cfg.bin"
end

--- Advanced: The language name of game language `code`.
function GT.language(code, ...)
  local c = tonumber(code)
  if c and c >= 0 and type(VRFW.files.game_languages) == "function" then
    local ok, t = pcall(VRFW.files.game_languages)
    local l = ok and type(t) == "table" and t[math.floor(c) + 1] or nil
    if type(l) == "string" then return l end
  end
  if select("#", ...) > 0 then
    return (...)
  end
  return FALLBACK
end

--- VRFW.names.without_furigana(s): text `s` of a game text table with each `[kanji/kana]` reduced to its kanji, outer spaces trimmed. Call: anywhere.
function GT.without_furigana(s)
  return (s:gsub("%[([^/%]]*)/[^%]]*%]", "%1"):gsub("^%s+", ""):gsub("%s+$", ""))
end

--- VRFW.names.furigana_reading(s): text `s` with each `[kanji/kana]` replaced by its kana (the reading a name sorts by). Call: anywhere.
function GT.furigana_reading(s)
  return (s:gsub("%[[^/%]]*/([^%]]*)%]", "%1"))
end

--- VRFW.names.is_placeholder(s): true for a text row that holds no text a player reads: empty, or the game's `<…>` placeholder. Call: anywhere.
function GT.is_placeholder(s)
  return type(s) ~= "string" or s == "" or s:sub(1, 1) == "<"
end

-- Text `text` of row `id` as the game holds it when the file has only a filling (VRFW.live_text), "" while the game has
-- no other; every other text as it is.
local function live(tbl, id, text)
  if tbl ~= "chara_text" or not VRFW.live_text.is_filling(text) then return text end
  return VRFW.live_text.get(id) or ""
end

local function read_file(lang, tbl, ids, key)
  local path = key or GT.text_key(lang, tbl)
  if ids == nil then return pcall(VRFW.files.text_rows, path) end
  return pcall(VRFW.files.text_rows, path, ids)
end

local function read(tbl, lang, ids, key)
  local ok, rows = read_file(lang, tbl, ids, key)
  if (not ok or type(rows) ~= "table") and key ~= nil then
    ok, rows = read_file(lang, tbl, ids)
  end
  if (not ok or type(rows) ~= "table") and lang ~= FALLBACK then
    ok, rows = read_file(FALLBACK, tbl, ids)
  end
  return ok and type(rows) == "table" and rows or nil
end

local function text_of(row)
  local v = type(row) == "table" and row[0] or nil
  return type(v) == "string" and v or false
end

--- Advanced: The file key of table `tbl` the game shows in language `lang` (a redirect's served copy); nil for the game's own file.
--- Before the game's first open of the table since its redirect was set, the key that open will get: a script that reads
--- the names at its load (before the title opens the texts) reads the table the game will show, not the game's own one.
function GT.shown_key(lang, tbl)
  if type(VRFW.files.opened) ~= "function" then return nil end
  local ok, last, _, target = pcall(VRFW.files.opened, GT.text_path(lang, tbl))
  if not ok then return nil end
  local key = last
  if key == nil then key = target end
  if type(key) == "string" and key ~= "" then return key end
  return nil
end

--- Advanced: The texts of `ids` in table `tbl` and language `lang`.
function GT.texts(tbl, lang, ids, key)
  local slot = key or (tbl .. "/" .. lang)
  local c = cache[slot]
  if c == nil then
    c = { rows = {}, all = nil }
    cache[slot] = c
  end
  if ids == nil then
    if c.all == nil then
      c.all = {}
      for id, row in pairs(read(tbl, lang, nil, key) or {}) do
        local s = text_of(row)
        if s then c.all[id] = s end
      end
      c.rows = c.all
    end
    return c.all
  end
  local need = {}
  if c.all == nil then
    for _, id in ipairs(ids) do
      if c.rows[id] == nil then need[#need + 1] = id end
    end
  end
  if #need > 0 then
    local rows = read(tbl, lang, need, key) or {}
    for _, id in ipairs(need) do c.rows[id] = text_of(rows[id]) end
  end
  local out = {}
  for _, id in ipairs(ids) do
    local s = c.rows[id]
    if s then out[id] = s end
  end
  return out
end

--- VRFW.names.text(tbl, id[, lang]): text `id` of game text table `tbl` in language `lang` (default: the game's language), from English when that language has no such text; furigana removed. nil when neither has it. Call: at load or in a handler.
function GT.text(tbl, id, lang)
  if type(id) ~= "number" or id == 0 then return nil end
  if lang == nil then
    local ok, l = pcall(VRFW.files.game_language)
    lang = ok and type(l) == "string" and l ~= "" and l or FALLBACK
  end
  for _, l in ipairs(lang == FALLBACK and { lang } or { lang, FALLBACK }) do
    local s = live(tbl, id, GT.texts(tbl, l, { id })[id])
    if not GT.is_placeholder(s) then return GT.without_furigana(s) end
  end
  return nil
end

local function names(tbl, ids, lang, keep_furigana)
  local texts = GT.texts(tbl, lang, ids)
  local out = {}
  for _, id in ipairs(ids) do
    local s = live(tbl, id, texts[id])
    if GT.is_placeholder(s) then
      s = ""
    elseif not keep_furigana then
      s = GT.without_furigana(s)
    end
    out[id] = s
  end
  return out
end

--- VRFW.names.chara_names(ids, lang[, keep_furigana]): the names of characters `ids` in language `lang`, from the game texts. Call: at load or in a handler.
function GT.chara_names(ids, lang, keep_furigana)
  return names("chara_text", ids, lang, keep_furigana)
end

--- VRFW.names.team_names(ids, lang[, keep_furigana]): the names of teams `ids` in language `lang`, from the game texts. Call: at load or in a handler.
function GT.team_names(ids, lang, keep_furigana)
  return names("team_text", ids, lang, keep_furigana)
end

--- VRFW.names.shown_team_names(ids, lang): the team names the game shows now (mod overrides included). Call: at load or in a handler.
function GT.shown_team_names(ids, lang)
  local Tags = VRFW.name_tags
  local texts = GT.texts("team_text", lang, ids, GT.shown_key(lang, "team_text"))
  local out = {}
  for _, id in ipairs(ids) do
    local s = texts[id]
    out[id] = (s and s ~= "") and GT.without_furigana(Tags.clean(s, lang)) or ""
  end
  return out
end

-- The chara_text ids of `cards`: card -> text id, and the list of those ids.
local function name_texts_of_cards(cards)
  local text_of_card, ids = {}, {}
  for _, card in ipairs(cards) do
    local okb, base = pcall(VRFW.character.base_of, card)
    local okc, ch = pcall(VRFW.character.character, okb and base or 0)
    local id = okc and type(ch) == "table" and math.floor(tonumber(ch.name_text) or 0) % 4294967296 or 0
    if id ~= 0 then
      text_of_card[card] = id
      ids[#ids + 1] = id
    end
  end
  return text_of_card, ids
end

-- Each card of `cards` with its name from `by_id` (text id -> name), "" when it has none.
local function names_of_cards(cards, text_of_card, by_id)
  local out = {}
  for _, card in ipairs(cards) do
    out[card] = by_id[text_of_card[card] or 0] or ""
  end
  return out
end

--- VRFW.names.card_names(cards, lang[, keep_furigana]): the names of cards in language `lang`, from the game texts. Call: at load or in a handler.
function GT.card_names(cards, lang, keep_furigana)
  local text_of_card, ids = name_texts_of_cards(cards)
  return names_of_cards(cards, text_of_card, GT.chara_names(ids, lang, keep_furigana))
end

--- VRFW.names.shown_chara_names(ids, lang): the character names the game shows now (mod overrides included). Call: at load or in a handler.
function GT.shown_chara_names(ids, lang)
  local Tags = VRFW.name_tags
  local texts = GT.texts("chara_text", lang, ids, GT.shown_key(lang, "chara_text"))
  local out, missing = {}, {}
  for _, id in ipairs(ids) do
    local s = live("chara_text", id, texts[id])
    if s and s ~= "" then
      out[id] = GT.without_furigana(Tags.clean(s, lang))
    else
      missing[#missing + 1] = id
    end
  end
  local own = #missing > 0 and GT.chara_names(missing, lang) or {}
  for _, id in ipairs(missing) do out[id] = own[id] or "" end
  return out
end

--- VRFW.names.shown_card_names(cards, lang): the card names the game shows now (mod overrides included). Call: at load or in a handler.
function GT.shown_card_names(cards, lang)
  local text_of_card, ids = name_texts_of_cards(cards)
  return names_of_cards(cards, text_of_card, GT.shown_chara_names(ids, lang))
end

--- VRFW.names.shown_card_name(card): the name the game shows now for card `card` in the game's language, "" when unknown. Call: in a handler.
function GT.shown_card_name(card)
  local ok, lang = pcall(VRFW.files.game_language)
  if not ok or type(lang) ~= "string" or lang == "" then return "" end
  local okn, names = pcall(GT.shown_card_names, { card }, lang)
  local s = okn and type(names) == "table" and names[card] or nil
  return type(s) == "string" and s or ""
end

return GT
