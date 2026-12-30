--- Advanced: Library: the name and the description of an item as the game shows them. The game gives menus the name with
--- its tags (`<FLC:ENDO>'s Headband`), which it draws as a name but measures as nothing.

local M = {}

local _, warn = VRFW.logger("item_text")

local ITEM_CONFIG = "data/common/gamedata/item/item_config"
local ITEM_TEXT = "data/common/text/%s/item_text"
local TEXT_LIST = "TEXT_INFO"
-- 1-based columns: the id, the name and the description every ITEM_*_INFO list shares; the id and the text of a TEXT_INFO row
local ITEM_ID, ITEM_NAME, ITEM_DESCRIPTION = 1, 3, 4
local TEXT_ID, TEXT_STRING = 1, 3
local NO_TEXT = 0

-- item id -> the text id of its name / its description, read once (the tables do not change while the game runs)
local name_ids, description_ids = nil, nil

-- Notes text id `text` of `item` in `ids`, when the row has one.
local function note(ids, item, text)
  if type(item) == "number" and type(text) == "number" and text ~= NO_TEXT then
    ids[VRFW.ids.unsigned(item)] = VRFW.ids.unsigned(text)
  end
end

-- Reads the text ids of every item, from the item_config lists of `[config.item_text] lists`.
local function load_ids()
  if name_ids ~= nil then return end
  name_ids, description_ids = {}, {}
  local file = VRFW.table_files.file_name(ITEM_CONFIG)
  for _, list in ipairs(VRFW.config("item_text.lists", nil, nil, nil, "VRFW")) do
    local ok, rows = pcall(VRFW.table.raw, file, list, { ITEM_ID, ITEM_NAME, ITEM_DESCRIPTION })
    if ok then
      for _, row in ipairs(rows) do
        note(name_ids, row[ITEM_ID], row[ITEM_NAME])
        note(description_ids, row[ITEM_ID], row[ITEM_DESCRIPTION])
      end
    else
      warn(string.format("item_config list %s is not readable (%s): its items have no name or description here", list, tostring(rows)))
    end
  end
end

--- VRFW.item_text.names(items, language): the names of the item ids `items` in game language `language` (`es`), their
--- name tags filled in, as a table item id -> name; an item without one is left out. Call: in a handler.
function M.names(items, language)
  load_ids()
  local texts, out = {}, {}
  for _, item in ipairs(items) do texts[#texts + 1] = name_ids[VRFW.ids.unsigned(item)] end
  local names = VRFW.names.texts("item_text", language, texts)
  for _, item in ipairs(items) do
    local id = VRFW.ids.unsigned(item)
    local name = names[name_ids[id] or NO_TEXT]
    if name ~= nil and name ~= "" then
      out[id] = VRFW.names.without_furigana(VRFW.name_tags.clean(name, language))
    end
  end
  return out
end

--- VRFW.item_text.descriptions(items, language): the descriptions of the item ids `items` in game language `language`
--- (`es`), as a table item id -> text; an item without one is left out. Call: in a handler.
function M.descriptions(items, language)
  load_ids()
  local ids, wanted, out = description_ids, {}, {}
  for _, item in ipairs(items) do
    local text = ids[VRFW.ids.unsigned(item)]
    if text ~= nil then
      wanted[text] = wanted[text] or {}
      table.insert(wanted[text], VRFW.ids.unsigned(item))
    end
  end
  if next(wanted) == nil then return out end
  local key = VRFW.table_files.file_name(string.format(ITEM_TEXT, language))
  local ok, rows = pcall(VRFW.table.raw, key, TEXT_LIST, { TEXT_ID, TEXT_STRING })
  if not ok then
    warn(string.format("item_text of language %s is not readable: %s", tostring(language), tostring(rows)))
    return out
  end
  for _, row in ipairs(rows) do
    local id, text = row[TEXT_ID], row[TEXT_STRING]
    if type(id) == "number" and type(text) == "string" and text ~= "" then
      for _, item in ipairs(wanted[VRFW.ids.unsigned(id)] or {}) do out[item] = text end
    end
  end
  return out
end

return M
