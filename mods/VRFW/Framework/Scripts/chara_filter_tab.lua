
CharaFilterTab = CharaFilterTab or {}

local info, warn = VRFW.logger("chara_filter_tab")

-- the type of the files that declare the tab (their [[add]] records)
local TYPE = "VRFW.Menu.CharaFilterTab"
-- the declaration's defaults (Framework/DeclSchemas/chara_filter_tab.toml)
local TAB_DEFAULTS = { icon = "icon_list_tab_filter08", symbol = "filter_symbol08" }
-- the tab's name when several declarations share it (each one is a group of its rows)
local SHARED_TAB_TEXT = "VRFW.chara_filter_tab_shared"
-- rows the filter's stored mask holds (bits of the u32 the store stub writes)
local MAX_ROWS = 32
-- the callback the test stub calls
local TAB_PASS = "CharaFilterTab.Pass"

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

-- the declared tab, or nil: every valid declaration (load order) is a group of its kind's rows; the first one gives
-- the icon and the symbol, its text names the tab unless several declarations share it
local function declared_tab()
  local tab = nil
  for _, f in ipairs(VRFW.declarations.entries(TYPE)) do
    local d = f.record
    local where = tostring(f.mod) .. ": [[add]] " .. tostring(d.name)
    if type(d.text) ~= "string" or d.text == "" then
      warn(where .. " has no text (left out)")
    elseif not Facts.known(d.rows) then
      warn(where .. ": rows \"" .. tostring(d.rows) .. "\" is not a rows kind (" .. table.concat(Facts.kinds(), ", ")
        .. ") (left out)")
    elseif tab and tab.kinds[d.rows] then
      warn(where .. ": rows \"" .. d.rows .. "\" are already in the tab (left out)")
    elseif tab then
      tab.groups[#tab.groups + 1] = { kind = d.rows, mod = tostring(f.mod) }
      tab.kinds[d.rows] = true
      tab.text = SHARED_TAB_TEXT
    else
      local icon = type(d.icon) == "string" and d.icon ~= "" and d.icon or TAB_DEFAULTS.icon
      local symbol = type(d.symbol) == "string" and d.symbol ~= "" and d.symbol or TAB_DEFAULTS.symbol
      tab = { text = d.text, icon = VRFW.crc32(icon), icon_off = VRFW.crc32(icon .. "_off"), symbol = VRFW.crc32(symbol),
        mod = tostring(f.mod), groups = { { kind = d.rows, mod = tostring(f.mod) } }, kinds = { [d.rows] = true } }
    end
  end
  return tab
end

-- the tab's rows, group by group: { name, text | text_id | label, group, of = the row's index in its kind }; the rows
-- past MAX_ROWS are left out with a warning
local function tab_rows(tab)
  local rows = {}
  for g, group in ipairs(tab.groups) do
    local kind_rows = Facts.rows(group.kind) or {}
    group.first = #rows + 1
    for i, r in ipairs(kind_rows) do
      if #rows >= MAX_ROWS then
        warn(string.format("%s: the tab holds %d rows: %s rows from %s on are left out", group.mod, MAX_ROWS, group.kind,
          tostring(r.name)))
        break
      end
      rows[#rows + 1] = { name = r.name, text = r.text, text_id = r.text_id, label = r.label, group = g, of = i }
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
    info(tab.mod .. " declares a player filter tab but its rows kinds have no rows: no tab")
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
  local count = string.format("%02X", #rows)
  if not (apply("CharaFilterTab.RowsTab", count) and apply("CharaFilterTab.RowsRebuild", count)) then
    VRFW.error("chara_filter_tab: the row count was not written (see the patch lines above): no tab")
    return
  end
  tab.album = extend_album()
  CharaFilterTab.rows = rows
  CharaFilterTab.tab = tab
  -- the bits of each group's rows: a player passes the tab when, in every group with a ticked row, he holds one
  for _, group in ipairs(tab.groups) do
    group.mask = 0
    for i = group.first, group.last do group.mask = group.mask + 2 ^ (i - 1) end
  end
  local names = {}
  for i, r in ipairs(rows) do names[i] = r.name end
  local kinds = {}
  for i, group in ipairs(tab.groups) do kinds[i] = group.kind end
  info(string.format("tab of %s in the season slot: %s, %d rows (%s)%s", tab.mod, table.concat(kinds, " + "), #rows,
    table.concat(names, " "), tab.album and "; the album's filter lists it too" or ""))
end

-- [card id] = mask of the tab's rows his character holds
local function build_masks(rows, groups)
  local of = {}
  for _, group in ipairs(groups) do
    local bit_of = {}
    for i = group.first, group.last do bit_of[rows[i].of] = 2 ^ (i - 1) end
    for card, set in pairs(Facts.cards(group.kind) or {}) do
      local m = of[card] or 0
      for row in pairs(set) do
        if bit_of[row] then m = bit32.bor(m, bit_of[row]) end
      end
      of[card] = m
    end
  end
  return of
end

-- the masks, built once and kept between starts (keyed by the tab's kinds: mod facts and game cards only)
local function card_masks()
  if CharaFilterTab.mask_of then return CharaFilterTab.mask_of end
  local rows, tab = CharaFilterTab.rows, CharaFilterTab.tab
  if not rows or not tab then return nil end
  local kinds = {}
  for i, group in ipairs(tab.groups) do kinds[i] = group.kind end
  CharaFilterTab.mask_of = VRFW.derived("chara_filter_masks." .. table.concat(kinds, "+"), nil,
    function() return build_masks(rows, tab.groups) end)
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

-- () -> n, tab text key, icon, icon_off, symbol, album (1 = the album's filter lists it), then per row: its text (a
-- text key, or a game text id as a number), its fallback label (the row's own label, else its name) (0 = no tab)
function CharaFilterTab.CmdTab()
  local rows, tab = CharaFilterTab.rows, CharaFilterTab.tab
  if not rows or not tab then return 0 end
  local out = {}
  for _, r in ipairs(rows) do
    out[#out + 1] = r.text_id or r.text or ""
    out[#out + 1] = r.label or r.name
  end
  return #rows, tab.text, tab.icon, tab.icon_off, tab.symbol, tab.album and 1 or 0, table.unpack(out)
end

start()
-- built at load, so neither a slot load nor the first filtered list builds it
if CharaFilterTab.rows then
  local ok, e = pcall(card_masks)
  if not ok then warn("the card index could not be built at load (" .. tostring(e) .. ")") end
end
