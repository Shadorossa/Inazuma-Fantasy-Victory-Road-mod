-- Advanced: The equip picker's item list as the post hook VRFW.EquipPickerListBuilt sees it: read its rows, write back a kept or reordered subset of them.
local M = {}

local Memory = VRFW.memory
local u32 = VRFW.ids.unsigned

-- The item list (ItemListSort's first argument): its row count, its row pointers, and the item id of a row.
local LIST_COUNT, LIST_ROWS, ROW_ITEM = 0x8, 0x10, 0x8
-- The picker view holds the list at + 0x1E0 and the rows' records (0x28 bytes each) from + 0x46BC (rebuild 0x1073610).
local VIEW_LIST, VIEW_RECORDS, RECORD_SIZE, MAX_ROWS = 0x1E0, 0x46BC, 0x28, 0x898
local RECORD_WORDS = math.floor(RECORD_SIZE / 4)
local ITEM_WORD = math.floor(ROW_ITEM / 4) + 1
-- The record's words the row call 0x1073220 makes the row's counts and its worn mark of (+ 0x10 and + 0x14, + 0x1C and
-- + 0x20, the byte + 0x25): none for an item the player does not have.
local COUNT_WORDS = { 5, 6, 8, 9, 10 }

--- Internal: The rows of picker list `list`: { n, words = { record words per row }, items = { item id per row } }; nil for no list or an empty one; nil and why for a list not laid out as the picker's.
function M.read(list)
  if type(list) ~= "number" or list == 0 then return nil end
  local n = Memory.read("u32", list + LIST_COUNT)
  if n == nil or n == 0 or n > MAX_ROWS then return nil end
  local rows = Memory.read_array("ptr", list + LIST_ROWS, n)
  if not rows then return nil, string.format("list 0x%X: row pointers not readable", list) end
  local records = list - VIEW_LIST + VIEW_RECORDS
  local out = { n = n, words = {}, items = {} }
  for i = 1, n do
    local at = rows[i] - records
    if at < 0 or at % RECORD_SIZE ~= 0 or at >= MAX_ROWS * RECORD_SIZE then
      return nil, string.format("row %d of list 0x%X is not a record of its view", i, list)
    end
    local words = Memory.read_array("u32", rows[i], RECORD_WORDS)
    if not words then return nil, string.format("row %d of list 0x%X not readable", i, list) end
    out.words[i] = words
    out.items[i] = u32(words[ITEM_WORD])
  end
  return out
end

--- Internal: Writes rows `picked` (indices into `rows` from M.read, in the new order; an index past rows.n names a record the caller added to rows.words) as list `list`: their records move to the front of the view's record array in that order, the other records are cleared as the rebuild clears them, and the count becomes #picked. Answers true, or false and why.
function M.write(list, rows, picked)
  local records = list - VIEW_LIST + VIEW_RECORDS
  local blank = {}
  for w = 1, RECORD_WORDS do blank[w] = 0 end
  local pointers = {}
  for i = 1, math.max(rows.n, #picked) do
    local record = records + (i - 1) * RECORD_SIZE
    pointers[i] = record
    local from = picked[i]
    if not Memory.write_array("u32", record, from and rows.words[from] or blank) then
      return false, string.format("list 0x%X not writable at record %d", list, i)
    end
  end
  if not (Memory.write_array("ptr", list + LIST_ROWS, pointers) and Memory.write("u32", list + LIST_COUNT, #picked)) then
    return false, string.format("list 0x%X not writable", list)
  end
  return true
end

--- Internal: Keeps the rows of list `list` whose item is in `set` (item id -> true), in the built order, when the list
--- is the picker of `own` (item id -> true: it holds at least one of them). Answers the kept count and the row count;
--- nil for no list, nil and why for another picker's list; false and why for a list not laid out as a picker's or not
--- writable.
function M.keep(list, set, own)
  local rows, why = M.read(list)
  if not rows then
    if why then return false, why end
    return nil
  end
  local kept, own_rows = {}, 0
  for i, item in ipairs(rows.items) do
    if own[item] then own_rows = own_rows + 1 end
    if set[item] then kept[#kept + 1] = i end
  end
  if own_rows == 0 then
    return nil, string.format("a list of %d row(s) without the picker's items is another picker's", rows.n)
  end
  local ok, err = M.write(list, rows, kept)
  if not ok then return false, err end
  return #kept, rows.n
end

-- A row record's first word is the inventory handle the picker hands its script (UpdateItemEquipLine, the row's
-- call 0x1073220 reads word 1, else word 2 when it is 0).
local HANDLE_WORD = 1

--- Internal: Puts a lead row per handle of `handles`, in their order, before the first row of list `list` when the list is
--- the picker of `own` (item id -> true: it holds at least one of them): copies of the first row's record with these
--- handles, values no inventory handle takes, so the screen's script draws and runs those tiles itself. Answers the row
--- count with them; nil for no list, nil and why for another picker's list; false and why for a full list, one not laid
--- out as a picker's or not writable.
function M.lead(list, handles, own)
  local rows, why = M.read(list)
  if not rows then
    if why then return false, why end
    return nil
  end
  local own_rows = 0
  for _, item in ipairs(rows.items) do
    if own[item] then own_rows = own_rows + 1 end
  end
  if own_rows == 0 then
    return nil, string.format("a list of %d row(s) without the picker's items is another picker's", rows.n)
  end
  if rows.n + #handles > MAX_ROWS then
    return false, string.format("list 0x%X is full (%d rows): no lead row", list, rows.n)
  end
  local picked = {}
  for i, handle in ipairs(handles) do
    local words = {}
    for w, v in ipairs(rows.words[1]) do words[w] = v end
    words[HANDLE_WORD] = handle
    rows.words[rows.n + i] = words
    picked[i] = rows.n + i
  end
  for i = 1, rows.n do picked[#picked + 1] = i end
  local ok, err = M.write(list, rows, picked)
  if not ok then return false, err end
  return #picked
end

--- Advanced: The first handle of the missing rows (VRFW.picker_list.missing): far above every inventory handle (they
--- count up from 0) and below the lead rows' (they count down from 0xFFFFFFFF); MISSING_SPAN handles from it.
M.MISSING_BASE, M.MISSING_SPAN = 0xFFF00000, 0x10000

--- Internal: Adds a row per entry of `missing` ({ handle, item } in their order) to list `list`, as copies of record
--- `template` (the record words of one of the picker's rows; a blank record without one: an empty list) with that handle
--- (VRFW.picker_list.MISSING_BASE on), that item and no copies: the rows of the items the player does not have yet. With `rank` (item id -> its
--- place in the picker's whole order) every row stands at its place in that order, the list's own rows keeping their
--- built order among equals; without it the added rows follow the list's own. Answers the row count and the record
--- words of the list's first row (the template of a later empty list); nil for no list, false and why for a full list,
--- one not laid out as a picker's or not writable.
function M.missing(list, missing, template, rank)
  if type(list) ~= "number" or list == 0 then return nil end
  local rows, why = M.read(list)
  if rows == nil and why then return false, why end
  rows = rows or { n = 0, words = {}, items = {} }
  template = rows.words[1] or template
  if template == nil then
    template = {}
    for w = 1, RECORD_WORDS do template[w] = 0 end
  end
  local count = rows.n + #missing
  if count > MAX_ROWS then
    return false, string.format("list 0x%X would hold %d rows (at most %d): no missing row", list, count, MAX_ROWS)
  end
  local order = {}
  for i = 1, rows.n do order[i] = { at = i, item = rows.items[i] } end
  for k, row in ipairs(missing) do
    local words = {}
    for w, v in ipairs(template) do words[w] = v end
    for _, w in ipairs(COUNT_WORDS) do words[w] = 0 end
    words[HANDLE_WORD] = row.handle
    words[ITEM_WORD] = row.item
    rows.words[rows.n + k] = words
    order[rows.n + k] = { at = rows.n + k, item = row.item }
  end
  if rank ~= nil then
    local last = math.huge
    table.sort(order, function(a, b)
      local ra, rb = rank[a.item] or last, rank[b.item] or last
      if ra ~= rb then return ra < rb end
      return a.at < b.at
    end)
  end
  local picked = {}
  for i, row in ipairs(order) do picked[i] = row.at end
  local ok, err = M.write(list, rows, picked)
  if not ok then return false, err end
  return count, template
end

--- Internal: The members the item build resolved for the picker tabs of `items_type` (`VRFW.Menu.KitTabItems`,
--- `VRFW.Menu.EmblemTabItems`; docs/framework/kit-tabs.md): tab key -> { [item id] = true }, the set of the tab keys
--- whose mod has every module mod switched off (`modules_off`: an empty tab the player chose, not a fault) and, for a
--- series' crest tab, tab key -> { [crest] = the name text of the series' team that wears it }.
function M.tab_items(items_type)
  local out, modules_off, names = {}, {}, {}
  for _, f in ipairs(VRFW.files.declarations(items_type)) do
    for _, d in ipairs(type(f.data) == "table" and type(f.data.add) == "table" and f.data.add or {}) do
      if type(d.id) == "string" and type(d.items) == "table" then
        local set = out[d.id] or {}
        for _, item in ipairs(d.items) do set[u32(item)] = true end
        out[d.id] = set
        if d.modules_off == true then modules_off[d.id] = true end
        for _, pair in ipairs(type(d.team_names) == "table" and d.team_names or {}) do
          names[d.id] = names[d.id] or {}
          names[d.id][u32(pair[1])] = u32(pair[2])
        end
      end
    end
  end
  return out, modules_off, names
end

local Tabs = {}
Tabs.__index = Tabs

--- Advanced: The tabs of one equip picker (docs/framework/kit-tabs.md), read once:
--- - the mods' tabs, from the declarations of `spec.type_name` (`VRFW.Menu.KitTab`, `VRFW.Menu.EmblemTab`);
--- - one tab per declared series (`VRFW.Series`, docs/framework/series.md), with its key, order, icons and name.
--- The item build resolved the members of every tab (`spec.items_type`). `spec.members(d, ctx)` gives one mod tab's
--- members: { [item id] = true } and a text saying where they come from (for the log); `ctx` holds `items` (tab key ->
--- the build's members), `modules_off` and `names`. `spec.known(set)` (optional) keeps the members the picker can
--- show and answers how many it left out. `spec.word` names the items in the log ("kit"), `spec.info` / `spec.warn`
--- log. Every tab keeps its `order`, `icon`, `icon_off` and, for a series, `series_key`, `series_text` and `teams`
--- (crest -> team name text); the shared checks and the bar order are made here, each picker keeps only its own rules.
function M.tabs(spec)
  return setmetatable({ spec = spec, all = nil, by_key = {}, active = nil }, Tabs)
end

local function count(set)
  local n = 0
  for _ in pairs(set) do n = n + 1 end
  return n
end

-- The sprite id of a series tab icon ("#/<atlas path>:<sprite>", the sprite of the tab icon atlas); 0 for none.
local function sprite_id(icon)
  local sprite = type(icon) == "string" and icon:match(":([^:]+)$") or nil
  return sprite and u32(VRFW.declarations.id_of(sprite) or 0) or 0
end

--- Internal: Adds tab `tab` whose members are `set` (from `source`, for the log), unless it has none or its key is
--- taken; `where` names its declaration in the log. A series with nothing of this picker has no tab, as designed
--- (docs/framework/series.md §9): an info line, not a warning.
function Tabs:add(where, tab, set, source)
  local spec = self.spec
  local n = count(set)
  if n == 0 and tab.off then
    spec.info(string.format("%s: tab %s: the module mods of %s are switched off: left out", where, tab.key, tab.mod))
  elseif n == 0 and tab.series_key then
    spec.info(string.format("%s: no %s of the series: no tab", where, spec.word))
  elseif n == 0 then
    spec.warn(string.format("%s: tab %s: no %s to list (%s): left out", where, tab.key, spec.word, tostring(source)))
  elseif self.by_key[tab.key] then
    spec.warn(string.format("%s: tab %s is declared twice: left out", where, tab.key))
  else
    tab.set, tab.count, tab.off = set, n, nil
    self.all[#self.all + 1] = tab
    self.by_key[tab.key] = tab
    spec.info(string.format("tab %s: %d %s(s) (%s)", tab.key, n, spec.word, tostring(source)))
  end
end

--- Internal: The members `set` the picker can show (`spec.known`), with the count left out added to `source`.
function Tabs:known(set, source)
  if self.spec.known == nil then return set, source end
  local kept, left = self.spec.known(set)
  return kept, string.format("%s, %d not in the game's table", source, left)
end

--- Advanced: The tabs in bar order (read at the first call).
function Tabs:load()
  if self.all then return self.all end
  local spec, D = self.spec, VRFW.declarations
  self.all = {}
  local items, modules_off, names = M.tab_items(spec.items_type)
  local ctx = { items = items, modules_off = modules_off, names = names }
  local schema, why = D.schema(spec.type_name)
  if not schema then
    spec.warn(why .. ": the " .. spec.word .. " picker has no mod tabs")
  end
  for _, d in ipairs(schema and D.load(schema, spec.warn) or {}) do
    local set, source = spec.members(d, ctx)
    set, source = self:known(set or {}, source)
    local v = d.v
    self:add(d.where, { key = d.key, mod = d.mod, order = v.order or 0, icon = u32(D.id_of(v.icon)),
      icon_off = u32(D.id_of(v.icon_off or v.icon)), off = modules_off[d.key] }, set, source)
  end
  local ok, declared = pcall(VRFW.character.declared_series)
  for _, s in ipairs(ok and type(declared) == "table" and declared or {}) do
    local set, source = self:known(items[s.key] or {}, "the series' kits and crests the item build resolved")
    local icon = sprite_id(s.icon)
    self:add("series " .. tostring(s.key), { key = s.key, mod = s.mod, order = tonumber(s.order) or 0, icon = icon,
      icon_off = s.icon_off ~= "" and sprite_id(s.icon_off) or icon, series_key = s.key,
      series_text = u32(s.name_text or 0), teams = names[s.key] or {} }, set, source)
  end
  if #self.all == 0 then
    spec.info("no " .. spec.word .. " tab: no mod declares one and no series lists any")
  end
  table.sort(self.all, function(a, b)
    if a.order ~= b.order then return a.order < b.order end
    return a.key < b.key
  end)
  return self.all
end

--- Advanced: Reads the tabs now (at the script's load, so the picker's commands answer from them); a failure is read
--- again at the first use.
function Tabs:preload()
  local ok, why = pcall(self.load, self)
  if not ok then
    self.all, self.by_key = nil, {}
    self.spec.warn("tabs not read at load (" .. tostring(why) .. "): read again at the first use")
  end
end

--- Advanced: The tab of key `key`; nil when there is none.
function Tabs:get(key)
  self:load()
  return type(key) == "string" and self.by_key[key] or nil
end

--- Advanced: The tabs for the picker's bar: array of { key, mod, icon, icon_off, emblems } (`emblems` = the member
--- count, the field VRFW.equip_grid reads for every mod tab).
function Tabs:list()
  local out = {}
  for i, tab in ipairs(self:load()) do
    out[i] = { key = tab.key, mod = tab.mod, icon = tab.icon, icon_off = tab.icon_off, emblems = tab.count }
  end
  return out
end

--- Advanced: Keeps the picker's list to tab `key` from its next rebuild on ("" for no tab); answers its member count.
function Tabs:select(key)
  self.active = self:get(key)
  if type(key) == "string" and key ~= "" and self.active == nil then
    self.spec.warn("select: no tab " .. key)
  end
  return self.active and self.active.count or 0
end

--- Advanced: The name texts tab `tab` gives member `item`: the team of the series that wears it and the series (each
--- 0 when none: a mod tab names its items as anywhere else).
function Tabs:names(tab, item)
  if tab == nil or tab.series_key == nil then return 0, 0 end
  return tab.teams[u32(item or 0)] or 0, tab.series_text
end

--- Advanced: Keeps the rows of the active tab's members in the rebuilt list `list` (the post hook
--- VRFW.EquipPickerListBuilt), when it is the picker of `own` (item id -> true); logs what it did.
function Tabs:keep(list, own)
  local tab, spec = self.active, self.spec
  if tab == nil then return end
  local kept, rows = M.keep(list, tab.set, own)
  if kept == nil then
    if rows then spec.info(string.format("filter: tab %s: %s: list left as built", tab.key, rows)) end
  elseif kept == false then
    spec.warn(string.format("filter: tab %s: %s", tab.key, rows))
  else
    spec.info(string.format("filter: tab %s (mod %s): %d of %d %s(s) kept", tab.key, tab.mod, kept, rows, spec.word))
  end
end

return M
