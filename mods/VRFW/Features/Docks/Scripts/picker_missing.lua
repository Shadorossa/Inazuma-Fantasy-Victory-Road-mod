-- vrfw: order = 189
-- Missing tiles of the equip pickers (docs/framework/emblem-grid.md «Missing items»): while a picker asks for them
-- (CMND_VRFW_PICKER_MISSING), its rebuilt list holds a row for every item of the picker's album the player does not
-- have yet, each at its place in the album's order, so the grid draws it as a disabled tile. The album (the picker's
-- items in their order) is the asking mod's: its script hands it over once (PickerMissing.Album). A missing item is
-- listed under the same rules as the player's own items: the open mod tab's members and the series the list's filter
-- allows. Nothing runs per frame: the rows are made when the game rebuilds the list (kit_tabs.lua, emblem_tabs.lua).
PickerMissing = PickerMissing or {}

local PickerList = VRFW.picker_list
local Catalogue = VRFW.catalogue
local u32 = VRFW.ids.unsigned

local info, warn = VRFW.logger("picker_missing")

local albums = {}          -- picker kind -> { items = { item id in order }, rank = { item id -> place }, keep_sorts, never, hidden }
local shown = nil          -- the picker kind whose list gets missing rows now (nil = none)
local series = nil         -- series type -> true the list's filter allows (nil = every series)
local templates = {}       -- picker kind -> the record words of a row of its list (an empty list copies them)
local rows_made = 0        -- the missing rows of the last rebuild

--- Export PickerMissing.Album(kind, items, keep_sorts, never, hidden): the album of picker `kind` ("kit", "emblem", "synergy", "tactic"): `items` every item
--- id of the picker in its order (an item's missing row has the handle VRFW.picker_list.MISSING_BASE + its place, so a
--- handle names the same item in every rebuild); `keep_sorts` the sort types under which the player's own items keep the game's order
--- and the missing ones follow them (an array; true = every sort type; nil = none); `never` the items of the album that never get a missing tile
--- (an array; nil = none): one the player has keeps its place, one he lacks is not shown; `hidden` the items the picker
--- never shows, not even one the player has (an array, in the album or not; nil = none): it stays in the save. Answers the
--- album's item count.
function PickerMissing.Album(kind, items, keep_sorts, never, hidden)
  if type(kind) ~= "string" or type(items) ~= "table" then
    warn("album: a kind and an item list are needed")
    return 0
  end
  local album = { items = {}, rank = {}, keep_sorts = {}, never = {}, hidden = {} }
  for _, item in ipairs(items) do
    local id = u32(item)
    if id ~= 0 and album.rank[id] == nil and #album.items < PickerList.MISSING_SPAN then
      album.items[#album.items + 1] = id
      album.rank[id] = #album.items
    end
  end
  album.keep_every_sort = keep_sorts == true
  for _, sort in ipairs(type(keep_sorts) == "table" and keep_sorts or {}) do
    album.keep_sorts[sort] = true
  end
  local left_out = 0
  for _, item in ipairs(type(hidden) == "table" and hidden or {}) do
    album.hidden[u32(item)] = true
  end
  for _, item in ipairs(type(never) == "table" and never or {}) do
    local id = u32(item)
    if album.rank[id] ~= nil and not album.never[id] then
      album.never[id] = true
      left_out = left_out + 1
    end
  end
  albums[kind] = album
  info(string.format("album %s: %d item(s), %d never shown missing", kind, #album.items, left_out))
  return #album.items
end

--- CMND_VRFW_PICKER_MISSING(kind) -> the first missing row handle (VRFW.picker_list.MISSING_BASE): from the next
--- rebuild on, the list of picker `kind` holds its missing items; "" ends it (0).
function PickerMissing.Show(kind)
  rows_made, series = 0, nil
  if type(kind) ~= "string" or kind == "" then
    shown = nil
    return 0
  end
  if albums[kind] == nil then
    warn("show " .. kind .. ": no album handed over: no missing tile")
    shown = nil
    return 0
  end
  shown = kind
  return PickerList.MISSING_BASE
end

--- CMND_VRFW_PICKER_MISSING_SERIES(all, type...): the series the list's next rebuild allows (`all` true: every series).
function PickerMissing.Series(all, ...)
  if all == true then
    series = nil
    return
  end
  series = {}
  for _, ty in ipairs({ ... }) do
    series[ty] = true
  end
end

--- CMND_VRFW_PICKER_MISSING_ITEM(handle) -> the item id of missing row `handle` of the shown picker, 0 for any other handle.
function PickerMissing.Item(handle)
  local album = shown and albums[shown]
  if album == nil or type(handle) ~= "number" then return 0 end
  return album.items[handle - PickerList.MISSING_BASE + 1] or 0
end

--- CMND_VRFW_PICKER_MISSING_ROWS() -> the missing rows of the list's last rebuild.
function PickerMissing.Rows()
  return rows_made
end

-- Takes the rows of the items `hidden` (item id -> true) out of list `list`, whose rows are `rows`; answers the rows left.
local function drop_hidden(kind, list, rows, hidden)
  local kept = {}
  for i, item in ipairs(rows.items) do
    if not hidden[item] then kept[#kept + 1] = i end
  end
  if #kept == rows.n then return rows end
  -- an emptied list still needs a record to copy for its missing rows
  templates[kind] = templates[kind] or rows.words[1]
  local ok, why = PickerList.write(list, rows, kept)
  if not ok then
    warn(kind .. ": hidden items: " .. tostring(why))
    return rows
  end
  return PickerList.read(list)
end

-- True when the list's filter lets item `item` through (an item with no series only when every series is allowed).
local function allowed(item)
  if series == nil then return true end
  for ty in pairs(Catalogue.item_series()[item] or {}) do
    if series[ty] then return true end
  end
  return false
end

--- Internal: The rebuilt list `list` of picker `kind` (sorted by `sort`) loses its album's hidden items and gets its missing rows: the album's items it
--- lacks that the open tab lists (`members`, item id -> true; nil = every item) and the filter allows. Called by the
--- picker's post hook of VRFW.EquipPickerListBuilt after the tab's own filter, through VRFW.call_script (kit_tabs.lua,
--- emblem_tabs.lua and synergy_categories.lua run in VMs of their own: this script's global is not theirs).
function PickerMissing.apply(kind, list, sort, members)
  if shown ~= kind then return end
  local album = albums[kind]
  local rows = PickerList.read(list)
  if rows and next(album.hidden) ~= nil then rows = drop_hidden(kind, list, rows, album.hidden) end
  local present = {}
  for _, item in ipairs(rows and rows.items or {}) do present[item] = true end
  local missing = {}
  for place, item in ipairs(album.items) do
    if not present[item] and not album.never[item] and not album.hidden[item] and (members == nil or members[item]) and allowed(item) then
      missing[#missing + 1] = { handle = PickerList.MISSING_BASE + place - 1, item = item }
    end
  end
  rows_made = 0
  if #missing == 0 then return end
  local rank = not (album.keep_every_sort or album.keep_sorts[sort]) and album.rank or nil
  local count, template = PickerList.missing(list, missing, templates[kind], rank)
  if count == nil then return end
  if count == false then
    warn(kind .. ": " .. tostring(template))
    return
  end
  templates[kind] = template
  rows_made = #missing
  info(string.format("%s: %d missing of %d tile(s), %s", kind, #missing, count, rank and "in the album's order" or "after the own ones"))
end

-- The special tactics have no tabs and so no script of their own: their list gets its missing rows here.
VRFW.on("hook:VRFW.EquipPickerListBuilt:post", function(ev)
  PickerMissing.apply("tactic", ev.args[1], ev.args[2])
  return nil
end)
