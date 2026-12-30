-- vrfw: order = 100

CharaFilterTab = CharaFilterTab or {}

local info, warn = VRFW.logger("chara_filter_tab")

-- the type of the files that declare the tabs (their [[add]] records)
local TYPE = "VRFW.Menu.CharaFilterTab"
-- rows with card masks all the tabs hold together (bits of the u32 the store stub writes, prebuilt/chara_filter.rs
-- `MAX_ROWS`)
local MAX_ROWS = 32
-- rows one tab lists: the native row loops compare with a signed byte
local MAX_LISTED = 127
-- the callback the test stub calls
local TAB_PASS = "CharaFilterTab.Pass"
-- the fact kinds a tab may list: the ones the framework's card masks are built for (prebuilt table
-- chara_filter_masks, script/prebuilt/chara_filter.rs `TAB_KINDS`)
local TAB_KINDS = { body_build = true, passive_tags = true }
-- the fact kinds a tab lists only in a window a script's player list opens (VRFW.chara_filter_window): that list tests
-- them itself, so they have no card masks; their tabs come after the others
local LIST_KINDS = { club = true, mods = true }

local u32 = VRFW.ids.unsigned
local rd = VRFW.memory.read
local Facts = VRFW.chara_facts

local function apply(name, arg)
  local ok, r = pcall(VRFW.patch.apply, name, arg)
  if not ok then
    warn(name .. ": " .. tostring(r))
    return false
  end
  return r == true
end

-- the window's native tab types: (bank list, album list) as the code reads them; nil, why when not readable
local function native_tab_types()
  local ok1, types = pcall(VRFW.game.symbol, "Card.CharaFilterTabTypes")
  local ok2, count = pcall(VRFW.game.symbol, "Card.CharaFilterTabCount")
  if not (ok1 and ok2 and types and count) then return nil, nil, "the tab list sites are not on this build" end
  -- the album table's lea is the site; the bank table's lea is 10 bytes before it
  local function table_at(lea)
    local rel = rd("u32", lea + 3)
    if not rel then return nil end
    if rel >= 0x80000000 then rel = rel - 0x100000000 end
    return lea + 7 + rel
  end
  -- the count function: mov eax, <bank count> 5 bytes before the site's mov edx, <album count>
  local n_bank, n_album = rd("u8", count - 5), rd("u8", count)
  local bank_at, album_at = table_at(types - 10), table_at(types)
  if not (n_bank and n_album and bank_at and album_at) then return nil, nil, "the tab lists are not readable" end
  local bank, album = {}, {}
  for i = 1, n_bank do bank[i] = rd("u8", bank_at + i - 1) end
  for i = 1, n_album do album[i] = rd("u8", album_at + i - 1) end
  return bank, album
end

-- the album's tab list gains the season slot's type after its last tab; true when written
local function extend_album()
  local bank, album, why = native_tab_types()
  if not bank then
    info(why .. ": the album's filter keeps its tabs")
    return false
  end
  -- the season slot is the bank list's last tab (the one the framework leaves out)
  local season = bank[#bank]
  for _, t in ipairs(album) do
    if t == season then
      info("the album's tab list already has the season slot: nothing written")
      return true
    end
  end
  local list = {}
  for i, t in ipairs(album) do list[i] = t end
  list[#list + 1] = season
  if not apply("CharaFilterTab.AlbumTypes", { append = list }) then
    VRFW.error("chara_filter_tab: the album's tab list stub was not written (see the patch line above): the album's filter keeps its tabs")
    return false
  end
  if not apply("CharaFilterTab.AlbumCount", string.format("%02X", #list)) then
    VRFW.error("chara_filter_tab: the album's tab count was not written (see the patch line above): the album's filter keeps its tabs")
    return false
  end
  return true
end

-- the declared tabs, or nil: every valid declaration (load order) is a group of its kind's rows with a tab of its own,
-- the script lists' groups last
local function declared_tab()
  local tab = nil
  for _, f in ipairs(VRFW.declarations.entries(TYPE)) do
    local d = f.record
    local where = tostring(f.mod) .. ": [[add]] " .. tostring(d.id)
    if type(d.text) ~= "string" or d.text == "" then
      warn(where .. " has no text (left out)")
    elseif Facts.known(d.rows) and not TAB_KINDS[d.rows] and not LIST_KINDS[d.rows] then
      VRFW.error(string.format("chara_filter_tab: mods/%s/%s: [[add]] %s: rows \"%s\" is a fact kind a filter tab "
        .. "cannot list (only body_build, passive_tags, club, mods): left out", tostring(f.mod), tostring(f.file),
        tostring(d.id), tostring(d.rows)))
    elseif not TAB_KINDS[d.rows] and not LIST_KINDS[d.rows] then
      warn(where .. ": rows \"" .. tostring(d.rows) .. "\" is not a rows kind of a filter tab (body_build, passive_tags, "
        .. "club, mods) (left out)")
    elseif tab and tab.kinds[d.rows] then
      warn(where .. ": rows \"" .. d.rows .. "\" already have a tab (left out)")
    else
      tab = tab or { groups = {}, kinds = {} }
      local icon = tostring(d.icon)
      tab.groups[#tab.groups + 1] = { kind = d.rows, mod = tostring(f.mod), list = LIST_KINDS[d.rows] == true,
        text = d.text, icon = VRFW.crc32(icon), icon_off = VRFW.crc32(icon .. "_off"),
        symbol = VRFW.crc32(tostring(d.symbol)) }
      tab.kinds[d.rows] = true
    end
  end
  if tab then
    -- the groups every window lists first, in load order (the card masks' bit order), then the script lists' ones
    local ordered = {}
    for _, group in ipairs(tab.groups) do
      if not group.list then ordered[#ordered + 1] = group end
    end
    for _, group in ipairs(tab.groups) do
      if group.list then ordered[#ordered + 1] = group end
    end
    tab.groups = ordered
  end
  return tab
end

-- the native row loops count `n` rows (the tab builder and the full rebuild); true when both are written
local function write_row_count(n)
  if CharaFilterTab.row_count == n then return true end
  local count = string.format("%02X", n)
  if not (apply("CharaFilterTab.RowsTab", count) and apply("CharaFilterTab.RowsRebuild", count)) then
    return false
  end
  CharaFilterTab.row_count = n
  return true
end

-- every tab's rows, group by group: { name, text | text_id | label }. The rows with card masks come first and take the
-- filter's MAX_ROWS bits; a script list tests its own rows, so they take none. The rows past their limit are left out
-- with a warning.
local function tab_rows(tab)
  local rows = {}
  for _, group in ipairs(tab.groups) do
    group.first = #rows + 1
    local limit = group.list and #rows + MAX_LISTED or MAX_ROWS
    for _, r in ipairs(Facts.rows(group.kind) or {}) do
      if #rows >= limit then
        warn(string.format("%s: %s rows from %s on are left out (%s)", group.mod, group.kind, tostring(r.name),
          group.list and "a tab lists " .. MAX_LISTED .. " rows"
            or "the tabs the bank tests hold " .. MAX_ROWS .. " rows together"))
        break
      end
      rows[#rows + 1] = { name = r.name, text = r.text, text_id = r.text_id, label = r.label }
    end
    group.last = #rows
  end
  return rows
end

-- 8 little-endian bytes of a non-negative integer below 2^53, appended to `out`
local function push_u64(out, v)
  for _ = 1, 8 do
    out[#out + 1] = v % 256
    v = math.floor(v / 256)
  end
end

local function start()
  -- the sites are already written when the script reloads
  if CharaFilterTab.rows then return end
  local tab = declared_tab()
  if not tab then
    info("no mod declares a player filter tab: the season tab stays left out")
    return
  end
  local rows = tab_rows(tab)
  if #rows == 0 then
    info("the declared player filter tabs have no rows: no tab")
    return
  end
  local ok, at = pcall(VRFW.hook.address, TAB_PASS)
  if not (ok and type(at) == "number" and at > 0) then
    warn(TAB_PASS .. " is not installed (" .. tostring(at) .. "): no tab")
    return
  end
  if not apply("CharaFilterTab.Store") then
    VRFW.error("chara_filter_tab: the row store stub was not written (see the patch line above): no tab")
    return
  end
  local addr = {}
  push_u64(addr, at)
  if not apply("CharaFilterTab.Test", { append = addr }) then
    VRFW.error("chara_filter_tab: the test stub was not written after the row store stub (see the patch line above): no tab")
    return
  end
  CharaFilterTab.rows = rows
  CharaFilterTab.tab = tab
  -- the first tab's rows, so a build that refuses the write keeps the season tab left out; every tab change writes its own
  if not write_row_count(tab.groups[1].last) then
    CharaFilterTab.rows, CharaFilterTab.tab = nil, nil
    VRFW.error("chara_filter_tab: the row count was not written (see the patch lines above): no tab")
    return
  end
  tab.album = extend_album()
  -- the bits of each group's rows (0 = a script list's group, which that list tests): a player passes when, in every
  -- group with a ticked row, he holds one
  for _, group in ipairs(tab.groups) do
    group.mask = 0
    for i = group.first, group.list and 0 or group.last do group.mask = group.mask + 2 ^ (i - 1) end
  end
  local names = {}
  for i, r in ipairs(rows) do names[i] = r.name end
  local kinds = {}
  for i, group in ipairs(tab.groups) do kinds[i] = group.kind end
  info(string.format("%d tab(s) in the season slot: %s, %d rows (%s)%s", #kinds, table.concat(kinds, ", "), #rows,
    table.concat(names, " "), tab.album and "; the album's filter lists them too" or ""))
end

-- [card id] = mask of the tabs' rows his character holds: built in Rust from the same declarations, character tables
-- and archetype tags (VRFW.prebuilt chara_filter_masks)
local function card_masks()
  if CharaFilterTab.mask_of then return CharaFilterTab.mask_of end
  if not CharaFilterTab.rows then return nil end
  CharaFilterTab.mask_of = VRFW.prebuilt("chara_filter_masks")
  return CharaFilterTab.mask_of
end

-- (card, ticked row mask) -> 1 when, in every group with a ticked row, his character holds a ticked row of it
VRFW.on("hook:" .. TAB_PASS, function(ev)
  local ok, of = pcall(card_masks)
  if not ok or not of then
    if not CharaFilterTab.index_failed then
      CharaFilterTab.index_failed = true
      warn("the card index could not be built (" .. tostring(of) .. "): the tab filters nobody out")
    end
    return { ret = 1 }
  end
  local mine, ticked = of[u32(ev.args[1])] or 0, u32(ev.args[2])
  for _, group in ipairs(CharaFilterTab.tab.groups) do
    local wanted = bit32.band(ticked, group.mask)
    if wanted ~= 0 and bit32.band(mine, wanted) == 0 then return { ret = 0 } end
  end
  return { ret = 1 }
end)

-- () -> per tab, in order: its fact kind, first row, last row (1-based, over the rows of every tab), 1 = a script
-- list's tab (shown only in a window a script list opens), text key, icon, icon_off, symbol; nothing when there is none
function CharaFilterTab.CmdGroups()
  local tab = CharaFilterTab.tab
  if not tab then return end
  local out = {}
  for _, group in ipairs(tab.groups) do
    for _, v in ipairs({ group.kind, group.first, group.last, group.list and 1 or 0, group.text, group.icon,
      group.icon_off, group.symbol }) do
      out[#out + 1] = v
    end
  end
  return table.unpack(out)
end

-- (tab, 1-based) -> the rows of that tab, written into the native row loops for the list the window is about to build;
-- 0 = no such tab or not written
function CharaFilterTab.CmdRows(index)
  local group = CharaFilterTab.tab and CharaFilterTab.tab.groups[index]
  if not group then return 0 end
  local n = group.last - group.first + 1
  if not write_row_count(n) then
    warn("the row count " .. n .. " of the tab " .. group.kind .. " was not written (see the patch lines above)")
    return 0
  end
  return n
end

-- () -> n, album (1 = the album's filter lists the tabs), then per row of every tab: its text (a text key, or a game
-- text id as a number), its fallback label (the row's own label, else its name) (0 = no tab)
function CharaFilterTab.CmdTab()
  local rows, tab = CharaFilterTab.rows, CharaFilterTab.tab
  if not rows or not tab then return 0 end
  local out = {}
  for _, r in ipairs(rows) do
    out[#out + 1] = r.text_id or r.text or ""
    out[#out + 1] = r.label or r.name
  end
  return #rows, tab.album and 1 or 0, table.unpack(out)
end

start()
-- built at load, so neither a slot load nor the first filtered list builds it
if CharaFilterTab.rows then
  local ok, e = pcall(card_masks)
  if not ok then warn("the card index could not be built at load (" .. tostring(e) .. ")") end
end
