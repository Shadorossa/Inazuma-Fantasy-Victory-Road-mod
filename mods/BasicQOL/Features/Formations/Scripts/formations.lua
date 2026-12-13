-- BasicQOL's scripts of the extra formations (docs/mods/basicqol.md).
-- Reads formation_config, item_formation and item_text once (cached between starts) for the extra formations.
-- Extra formations: the formations the game has (its own unoffered ones and the ones the mods declare in Formations/) but
-- never puts in the formation picker. The picker's graft (mods/BasicQOL/Features/Formations/Graft/basicqol_formations) appends these lists and
-- orders the rows by the numbers of their names, through the commands of Features/Formations/formations.toml.
BasicQOL = BasicQOL or {}
BasicQOL.formations = BasicQOL.formations or {}
local formations = BasicQOL.formations

local RowText = require "lib/row_text"
local Places = VRFW.teams.random
local u32 = VRFW.ids.unsigned
local trim = VRFW.strings.trim
local log, warn = VRFW.logger("formations")

-- Players on the pitch in the two match sizes the game's pickers list.
local ELEVEN_A_SIDE = 11
local FIVE_A_SIDE = 5
-- The game's item_text noun list and its 1-based columns (schemas/text/text_noun.toml): id, form (0 = full name), text.
local NOUN_LIST = "NOUN_INFO"
local NOUN_ID, NOUN_FORM, NOUN_TEXT = 1, 2, 6
local NOUN_COLUMNS = { NOUN_ID, NOUN_FORM, NOUN_TEXT }
local FULL_NAME_FORM = 0
-- The item_text table of every language (`*` = the language folder).
local ITEM_TEXT_STEM = "data/common/text/*/item_text"
local FULL_WIDTH_DASH = "\239\188\141"
-- The formation table columns the lists read (a placement row is compared whole, so its table is read whole).
local FORMATION_COLUMNS = { "form_id", "noun_id", "placement_info" }

-- A placement row as text (its cells joined), so equal layouts give equal texts.
local function row_text(row)
  return RowText.join(RowText.cells(row, #row))
end

-- The placement rows of formation row `row`: the first index (0-based) and the count; nil when it has none.
local function placement_range(row)
  local slice = row.placement_info
  if type(slice) == "table" and slice.start and slice.count then
    return slice.start % 65536, slice.count % 65536
  end
end

-- Every formation of formation_config: id, noun, players, layout text and its defenders / midfielders / forwards.
local function read_formations()
  local rows = VRFW.table.rows("formation/formation", FORMATION_COLUMNS)
  local places = VRFW.table.rows("formation/formation_soccer_form_placement_info")
  local out = {}
  for _, row in ipairs(rows) do
    local entry = { id = u32(row.form_id), noun = u32(row.noun_id), players = 0, layout = "", lines = { 0, 0, 0 } }
    local start, count = placement_range(row)
    if start and start + count <= #places then
      local parts, line_of = {}, { [Places.POS_DF] = 1, [Places.POS_MF] = 2, [Places.POS_FW] = 3 }
      for k = start + 1, start + count do
        parts[#parts + 1] = row_text(places[k])
        local line = line_of[Places.placement_class(places[k].position_id)]
        if line then
          entry.lines[line] = entry.lines[line] + 1
        end
      end
      entry.players, entry.layout = count, RowText.join(parts, 2)
    end
    out[#out + 1] = entry
  end
  return out
end

-- noun id -> name of item_text file `key` (the full-name form when the noun has several; VRFW.table.raw keeps the
-- asked cells at their column numbers).
local function noun_names_of(key)
  local names = {}
  for _, row in ipairs(VRFW.table.raw(key, NOUN_LIST, NOUN_COLUMNS)) do
    local id, text = row[NOUN_ID], row[NOUN_TEXT]
    if type(id) == "number" and type(text) == "string" then
      id = u32(id)
      if names[id] == nil or (row[NOUN_FORM] == FULL_NAME_FORM and text ~= "") then
        names[id] = text
      end
    end
  end
  return names
end

-- noun id -> name in language `language`, else in the first language whose item_text reads.
local function noun_names(language)
  if type(language) == "string" then
    local ok, names = pcall(noun_names_of, VRFW.table_files.file_name((ITEM_TEXT_STEM:gsub("%*", language))))
    if ok then
      return names
    end
  end
  local last = "no item_text file"
  for _, key in ipairs(VRFW.table.keys(VRFW.table_files.file_name(ITEM_TEXT_STEM))) do
    local ok, names = pcall(noun_names_of, key)
    if ok then
      return names
    end
    last = tostring(names)
  end
  error(last)
end

-- The formation ids the game offers: every number of item_formation that is a formation id.
local function offered_ids(all)
  local known = {}
  for _, f in ipairs(all) do
    if f.id ~= 0 then
      known[f.id] = true
    end
  end
  local out = {}
  for _, row in ipairs(VRFW.table.rows("item/item_formation")) do
    for i = 1, #row do
      local id = type(row[i]) == "number" and u32(row[i]) or 0
      if known[id] then
        out[id] = true
      end
    end
  end
  return out
end

-- The formations of `players` the game never offers, each name once and each layout once (a copy of a layout is left
-- out: the picker would show two rows that play the same).
local function extras(all, offered, names, players)
  local function name_of(f)
    local name = trim(names[f.noun] or "")
    return name ~= "" and name or nil
  end
  local seen = {}
  for _, f in ipairs(all) do
    local name = offered[f.id] and name_of(f)
    if name then
      seen[name] = true
    end
  end
  local found, layouts = {}, {}
  for _, f in ipairs(all) do
    local name = f.id ~= 0 and f.players == players and not offered[f.id] and name_of(f)
    if name and not seen[name] then
      seen[name] = true
      found[#found + 1] = f
      layouts[f.layout] = (layouts[f.layout] or 0) + 1
    end
  end
  local out = {}
  for _, f in ipairs(found) do
    if layouts[f.layout] == 1 then
      out[#out + 1] = f.id
    end
  end
  return out
end

local function build_lists()
  local all = read_formations()
  local offered = offered_ids(all)
  local names = noun_names(nil)
  local lists = {
    eleven_extra = extras(all, offered, names, ELEVEN_A_SIDE),
    five_extra = extras(all, offered, names, FIVE_A_SIDE),
    game = {},
    five_game = {},
    sort_rows = {},
  }
  for _, f in ipairs(all) do
    if f.id ~= 0 then
      lists.sort_rows[#lists.sort_rows + 1] = { id = f.id, noun = f.noun, lines = f.lines }
    end
    if offered[f.id] then
      lists.game[#lists.game + 1] = f.id
      if f.players == FIVE_A_SIDE then
        lists.five_game[#lists.five_game + 1] = f.id
      end
    end
  end
  return lists
end

-- The lists the picker's graft reads through CMND_BASICQOL_FORMATION_LIST.
local PICKER_LISTS = { eleven_extra = true, five_extra = true, game = true, five_game = true }
local EMPTY = { eleven_extra = {}, five_extra = {}, game = {}, five_game = {}, sort_rows = {} }
local ok, built = pcall(VRFW.derived, "BasicQOL.formation_lists", nil, build_lists)
local lists = ok and built or EMPTY
if ok then
  log(string.format("%d extra formation(s), %d offered by the game; five-a-side: %d extra, %d offered",
    #lists.eleven_extra, #lists.game, #lists.five_extra, #lists.five_game))
else
  warn("formation tables not read (" .. tostring(built) .. "): the pickers list the game's own formations")
end

-- The leading numbers of a formation name ("4-4-2 F-Basic" -> 4, 4, 2; full-width digits and dashes read as ASCII).
local function name_numbers(name)
  local ascii = trim(name):gsub(FULL_WIDTH_DASH, "-"):gsub("\239\188([\144-\153])", function(c)
    return tostring(c:byte() - 144)
  end)
  local numbers = {}
  for digits in (ascii:match("^[%d%-%s]*") or ""):gmatch("%d+") do
    numbers[#numbers + 1] = tonumber(digits)
  end
  return numbers
end

local function compare_numbers(a, b)
  for i = 1, math.min(#a, #b) do
    if a[i] ~= b[i] then
      return a[i] < b[i] and -1 or 1
    end
  end
  if #a ~= #b then
    return #a < #b and -1 or 1
  end
  return 0
end

-- formation id -> sort group in `language`: names with the same leading numbers share a group; a name with none sorts
-- by its defenders / midfielders / forwards.
local function build_groups(language)
  local names = noun_names(language)
  local keyed = {}
  for _, f in ipairs(lists.sort_rows) do
    local name = names[f.noun]
    if name and trim(name) ~= "" then
      local numbers = name_numbers(name)
      keyed[#keyed + 1] = { id = f.id, numbers = #numbers > 0 and numbers or f.lines }
    end
  end
  table.sort(keyed, function(a, b)
    return compare_numbers(a.numbers, b.numbers) < 0
  end)
  local out, group, previous = {}, 0, nil
  for _, k in ipairs(keyed) do
    if previous == nil or compare_numbers(previous, k.numbers) ~= 0 then
      group, previous = group + 1, k.numbers
    end
    out[k.id] = group
  end
  return out
end

local groups_by_language = {}

-- the sort groups of language name `language` (nil: the default), built once per session (kept between starts)
local function groups_for(language)
  local key = language or "default"
  if groups_by_language[key] == nil then
    local built_ok, groups = pcall(VRFW.derived, "BasicQOL.formation_sort_groups." .. key, nil, function()
      return build_groups(language)
    end)
    if not built_ok then
      warn("formation sort groups not built (" .. tostring(groups) .. "): the pickers keep their order")
      groups = {}
    end
    groups_by_language[key] = groups
  end
  return groups_by_language[key]
end

local function groups_of(language_code)
  return groups_for(VRFW.names.language(language_code, nil))
end

-- the game's current language is built while the script loads (the loader's thread), not on the picker's first frame
do
  local ok, language = pcall(VRFW.files.game_language)
  if ok and type(language) == "string" and language ~= "" then
    groups_for(language)
  end
end

-- the answers as text, built once per list / language (the lists and groups never change while the game runs)
local list_texts, group_texts = {}, {}

--- CMND_BASICQOL_FORMATION_LIST(list): list `list` (eleven_extra, five_extra, game, five_game) as one text, its
--- formation ids in order separated by commas ("" when empty or unknown). One call per list: the picker asked one id
--- per call until 2026-11-24 (170 commands at each opening).
function formations.list(name)
  local text = list_texts[name]
  if text == nil then
    local list = PICKER_LISTS[name] and lists[name] or {}
    local parts = {}
    for i, id in ipairs(list) do parts[i] = VRFW.ids.decimal_text(id) end
    text = table.concat(parts, ",")
    list_texts[name] = text
  end
  return text
end

--- CMND_BASICQOL_FORMATION_GROUP(language_code): the sort groups of every formation for game language `language_code` as
--- one text, "id=group" pairs separated by commas (a formation not in it is unknown and sorts last). One call per
--- opening: the picker asked one formation per call until 2026-11-24 (132 commands).
function formations.group(language_code)
  local key = tostring(language_code)
  local text = group_texts[key]
  if text == nil then
    local parts = {}
    for id, group in pairs(groups_of(language_code)) do parts[#parts + 1] = VRFW.ids.decimal_text(id) .. "=" .. string.format("%d", group) end
    table.sort(parts)
    text = table.concat(parts, ",")
    group_texts[key] = text
  end
  return text
end
